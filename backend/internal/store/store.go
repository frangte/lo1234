// Package store keeps the small amount of data alo1234 persists on the server.
//
// What is stored (and nothing else):
//   - pairs.json   : "keep in touch" pairs: pair id + the two anonymous device ids + expiry. No messages.
//   - blocks.json  : who reported whom (device id / IP), so reported people are never matched again.
//   - sessions.jsonl: metadata for every chat (start, end, duration, message count, who ended). No messages.
//   - reports.jsonl: a report plus the transcript of that one reported chat, for moderators.
//
// Everything is plain files so the server needs no database to run. Swap for
// Postgres later by re-implementing the same methods.
package store

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"os"
	"path/filepath"
	"sync"
	"time"
)

const PairTTL = 30 * 24 * time.Hour

type Pair struct {
	ID      string    `json:"id"`
	A       string    `json:"a"`
	B       string    `json:"b"`
	Created time.Time `json:"created"`
	Expires time.Time `json:"expires"`
}

// Other returns the other device id of the pair, or "" if cid is not part of it.
func (p *Pair) Other(cid string) string {
	switch cid {
	case p.A:
		return p.B
	case p.B:
		return p.A
	}
	return ""
}

type SessionMeta struct {
	ID       string    `json:"id"`
	Start    time.Time `json:"start"`
	End      time.Time `json:"end"`
	Seconds  int       `json:"seconds"`
	Messages int       `json:"messages"`
	EndedBy  string    `json:"endedBy"` // skip | leave | disconnect | report
	Games    []string  `json:"games,omitempty"`
	Kept     bool      `json:"kept"`
}

type Line struct {
	From string    `json:"from"` // "reporter" | "reported"
	Text string    `json:"text"`
	At   time.Time `json:"at"`
}

type Report struct {
	ID          string    `json:"id"`
	At          time.Time `json:"at"`
	SessionID   string    `json:"sessionId"`
	ReporterCID string    `json:"reporterCid"`
	ReportedCID string    `json:"reportedCid"`
	ReportedIP  string    `json:"reportedIp"`
	Reason      string    `json:"reason,omitempty"`
	Transcript  []Line    `json:"transcript"`
}

type Store struct {
	dir string
	mu  sync.Mutex

	pairs   map[string]*Pair
	blocks  map[string]map[string]bool // reporter cid -> set of "cid:x" / "ip:y"
	strikes map[string][]time.Time     // "cid:x" / "ip:y" -> report times
	bans    map[string]Ban             // "cid:x" / "ip:y" -> ban set by a moderator
	done    map[string]Resolution      // report id -> what a moderator did with it
}

// Ban is a moderator's ban on a device id or IP.
type Ban struct {
	Key    string    `json:"key"` // "cid:x" or "ip:y"
	Until  time.Time `json:"until"`
	Reason string    `json:"reason,omitempty"`
	At     time.Time `json:"at"`
}

// Resolution records how a report was handled: "ignore" or "ban".
type Resolution struct {
	Action string    `json:"action"`
	At     time.Time `json:"at"`
}

func Open(dir string) (*Store, error) {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return nil, err
	}
	s := &Store{dir: dir, pairs: map[string]*Pair{}, blocks: map[string]map[string]bool{}, strikes: map[string][]time.Time{},
		bans: map[string]Ban{}, done: map[string]Resolution{}}
	_ = s.readJSON("pairs.json", &s.pairs)
	_ = s.readJSON("blocks.json", &s.blocks)
	_ = s.readJSON("bans.json", &s.bans)
	_ = s.readJSON("reports_done.json", &s.done)
	s.pruneLocked()
	return s, nil
}

func NewID() string {
	b := make([]byte, 12)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

// ---------- pairs ----------

func (s *Store) CreatePair(a, b string) *Pair {
	s.mu.Lock()
	defer s.mu.Unlock()
	now := time.Now()
	p := &Pair{ID: NewID(), A: a, B: b, Created: now, Expires: now.Add(PairTTL)}
	s.pairs[p.ID] = p
	s.savePairsLocked()
	return p
}

// Pair returns a valid (not expired) pair that includes cid.
func (s *Store) Pair(id, cid string) *Pair {
	s.mu.Lock()
	defer s.mu.Unlock()
	p := s.pairs[id]
	if p == nil || time.Now().After(p.Expires) || p.Other(cid) == "" {
		return nil
	}
	return p
}

func (s *Store) DeletePair(id, cid string) *Pair {
	s.mu.Lock()
	defer s.mu.Unlock()
	p := s.pairs[id]
	if p == nil || p.Other(cid) == "" {
		return nil
	}
	delete(s.pairs, id)
	s.savePairsLocked()
	return p
}

// ---------- blocks / reports ----------

// Block records that reporter never wants to see target (by device id and IP) again,
// and adds a strike against the target.
func (s *Store) Block(reporterCID, targetCID, targetIP string) {
	s.block(reporterCID, targetCID, targetIP, true)
}

// BlockOnly is "chặn" without a report: no strike against the target.
func (s *Store) BlockOnly(cid, targetCID, targetIP string) {
	s.block(cid, targetCID, targetIP, false)
}

func (s *Store) block(reporterCID, targetCID, targetIP string, strike bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	set := s.blocks[reporterCID]
	if set == nil {
		set = map[string]bool{}
		s.blocks[reporterCID] = set
	}
	set["cid:"+targetCID] = true
	if targetIP != "" {
		set["ip:"+targetIP] = true
	}
	if strike {
		now := time.Now()
		s.strikes["cid:"+targetCID] = append(s.strikes["cid:"+targetCID], now)
		if targetIP != "" {
			s.strikes["ip:"+targetIP] = append(s.strikes["ip:"+targetIP], now)
		}
	}
	s.writeJSON("blocks.json", s.blocks)
}

// Blocked reports whether a has blocked b (by device id or IP).
func (s *Store) Blocked(aCID, bCID, bIP string) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	set := s.blocks[aCID]
	return set != nil && (set["cid:"+bCID] || (bIP != "" && set["ip:"+bIP]))
}

// Banned is a temporary ban: banStrikes reports within banWindow ban the person for banFor.
const (
	banStrikes = 5
	banWindow  = 24 * time.Hour
	banFor     = time.Hour
)

func (s *Store) Banned(cid, ip string) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.bannedKeyLocked("cid:"+cid) || (ip != "" && s.bannedKeyLocked("ip:"+ip))
}

func (s *Store) bannedKeyLocked(k string) bool {
	now := time.Now()
	if b, ok := s.bans[k]; ok && now.Before(b.Until) {
		return true
	}
	var recent []time.Time
	for _, t := range s.strikes[k] {
		if now.Sub(t) < banWindow {
			recent = append(recent, t)
		}
	}
	s.strikes[k] = recent
	if len(recent) < banStrikes {
		return false
	}
	return now.Sub(recent[len(recent)-1]) < banFor
}

// BanKey bans "cid:x" / "ip:y" until the given time (moderator action).
func (s *Store) BanKey(key string, until time.Time, reason string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.bans[key] = Ban{Key: key, Until: until, Reason: reason, At: time.Now()}
	s.writeJSON("bans.json", s.bans)
}

// Unban lifts a moderator ban and forgets the report strikes for key.
func (s *Store) Unban(key string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.bans, key)
	delete(s.strikes, key)
	s.writeJSON("bans.json", s.bans)
}

// Bans lists the bans still in force.
func (s *Store) Bans() []Ban {
	s.mu.Lock()
	defer s.mu.Unlock()
	now := time.Now()
	out := []Ban{}
	for _, b := range s.bans {
		if now.Before(b.Until) {
			out = append(out, b)
		}
	}
	return out
}

// Resolve marks a report as handled.
func (s *Store) Resolve(reportID, action string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.done[reportID] = Resolution{Action: action, At: time.Now()}
	s.writeJSON("reports_done.json", s.done)
}

// Resolutions returns a copy of how reports were handled, by report id.
func (s *Store) Resolutions() map[string]Resolution {
	s.mu.Lock()
	defer s.mu.Unlock()
	out := make(map[string]Resolution, len(s.done))
	for k, v := range s.done {
		out[k] = v
	}
	return out
}

func (s *Store) SaveReport(r *Report) {
	s.appendJSONL("reports.jsonl", r)
}

func (s *Store) Reports(limit int) []Report {
	return readJSONL[Report](filepath.Join(s.dir, "reports.jsonl"), limit)
}

// ---------- session metadata ----------

func (s *Store) SaveSession(m *SessionMeta) {
	s.appendJSONL("sessions.jsonl", m)
}

func (s *Store) Sessions(limit int) []SessionMeta {
	return readJSONL[SessionMeta](filepath.Join(s.dir, "sessions.jsonl"), limit)
}

// ---------- housekeeping ----------

func (s *Store) Prune() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.pruneLocked()
}

func (s *Store) pruneLocked() {
	now := time.Now()
	changed := false
	for id, p := range s.pairs {
		if now.After(p.Expires) {
			delete(s.pairs, id)
			changed = true
		}
	}
	if changed {
		s.savePairsLocked()
	}
}

func (s *Store) savePairsLocked() { s.writeJSON("pairs.json", s.pairs) }

func (s *Store) readJSON(name string, v any) error {
	b, err := os.ReadFile(filepath.Join(s.dir, name))
	if err != nil {
		return err
	}
	return json.Unmarshal(b, v)
}

func (s *Store) writeJSON(name string, v any) {
	b, err := json.MarshalIndent(v, "", "  ")
	if err != nil {
		return
	}
	tmp := filepath.Join(s.dir, name+".tmp")
	if os.WriteFile(tmp, b, 0o600) == nil {
		_ = os.Rename(tmp, filepath.Join(s.dir, name))
	}
}

var appendMu sync.Mutex

func (s *Store) appendJSONL(name string, v any) {
	b, err := json.Marshal(v)
	if err != nil {
		return
	}
	appendMu.Lock()
	defer appendMu.Unlock()
	f, err := os.OpenFile(filepath.Join(s.dir, name), os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return
	}
	defer f.Close()
	_, _ = f.Write(append(b, '\n'))
}

// readJSONL returns the last `limit` records, newest first.
func readJSONL[T any](path string, limit int) []T {
	b, err := os.ReadFile(path)
	if err != nil {
		return nil
	}
	var out []T
	start := len(b)
	for i := len(b) - 1; i >= -1 && len(out) < limit; i-- {
		if i == -1 || b[i] == '\n' {
			line := b[i+1 : start]
			start = i
			if len(line) == 0 {
				continue
			}
			var v T
			if json.Unmarshal(line, &v) == nil {
				out = append(out, v)
			}
		}
	}
	return out
}
