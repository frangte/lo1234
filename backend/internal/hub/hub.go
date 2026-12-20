// Package hub matches strangers, relays their messages and runs their games.
package hub

import (
	"encoding/json"
	"log"
	"math/rand"
	"strings"
	"sync"
	"time"
	"unicode/utf8"

	"github.com/nakhoa/alo1234/backend/internal/game"
	"github.com/nakhoa/alo1234/backend/internal/region"
	"github.com/nakhoa/alo1234/backend/internal/store"
)

const (
	MaxTextRunes   = 1000
	transcriptKeep = 200 // lines kept in RAM per chat, only used if someone reports
)

// In is any message a client can send. See docs/protocol.md.
type In struct {
	T      string          `json:"t"`
	Text   string          `json:"text,omitempty"`
	On     bool            `json:"on,omitempty"`
	Game   string          `json:"game,omitempty"`
	Data   json.RawMessage `json:"data,omitempty"`
	Pair   string          `json:"pair,omitempty"`
	Pairs  []string        `json:"pairs,omitempty"`
	ID     string          `json:"id,omitempty"`
	Reason string          `json:"reason,omitempty"`
	Region string          `json:"region,omitempty"`
	Same   bool            `json:"same,omitempty"`
	Hide   bool            `json:"hide,omitempty"`
	Name   string          `json:"name,omitempty"`
	Gender string          `json:"gender,omitempty"`
	Avatar string          `json:"avatar,omitempty"`
}

// RegionWait is how long someone who prefers their own province waits before
// being matched with anyone.
var RegionWait = 10 * time.Second

type line struct {
	from *Client
	text string
	at   time.Time
}

type Room struct {
	id    string
	a, b  *Client
	start time.Time
	msgs  int
	lines []line

	game        game.Game
	players     [2]*Client
	pendingGame string
	inviter     *Client
	games       []string

	keep map[*Client]bool
	kept bool
}

func (r *Room) peer(c *Client) *Client {
	if r.a == c {
		return r.b
	}
	return r.a
}

type Hub struct {
	mu      sync.Mutex
	store   *store.Store
	rng     *rand.Rand
	clients map[*Client]bool
	byCID   map[string]*Client
	queue   []*Client
}

func New(s *store.Store) *Hub {
	h := &Hub{
		store:   s,
		rng:     rand.New(rand.NewSource(time.Now().UnixNano())),
		clients: map[*Client]bool{},
		byCID:   map[string]*Client{},
	}
	go h.loop()
	return h
}

func (h *Hub) loop() {
	t := time.NewTicker(15 * time.Second)
	prune := time.NewTicker(time.Hour)
	rematch := time.NewTicker(time.Second)
	for {
		select {
		case <-rematch.C:
			h.mu.Lock()
			h.matchQueue()
			h.mu.Unlock()
		case <-t.C:
			h.mu.Lock()
			n := len(h.clients)
			for c := range h.clients {
				c.sendJSON(map[string]any{"t": "online", "n": n})
			}
			h.mu.Unlock()
		case <-prune.C:
			h.store.Prune()
		}
	}
}

// Stats is used by the /api/stats endpoint.
func (h *Hub) Stats() map[string]int {
	h.mu.Lock()
	defer h.mu.Unlock()
	rooms := 0
	for c := range h.clients {
		if c.room != nil {
			rooms++
		}
	}
	return map[string]int{"online": len(h.clients), "searching": len(h.queue), "chats": rooms / 2}
}

func (h *Hub) register(c *Client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.clients[c] = true
	if old := h.byCID[c.cid]; old != nil && old != c {
		// Same device opened a second tab: the newest one wins for friend messages.
		old.sendJSON(map[string]any{"t": "replaced"})
	}
	h.byCID[c.cid] = c
	c.sendJSON(map[string]any{"t": "welcome", "online": len(h.clients), "guess": c.guess})
}

func (h *Hub) unregister(c *Client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if !h.clients[c] {
		return
	}
	delete(h.clients, c)
	h.dequeue(c)
	h.endRoom(c, "disconnect")
	if h.byCID[c.cid] == c {
		delete(h.byCID, c.cid)
		h.notifyPresence(c, false)
	}
}

func (h *Hub) handle(c *Client, in *In) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if !h.clients[c] {
		return
	}
	switch in.T {
	case "hello":
		h.hello(c, in.Pairs)
	case "find":
		h.find(c, in)
	case "cancel":
		h.dequeue(c)
	case "leave":
		h.endRoom(c, "leave")
	case "msg":
		h.msg(c, in.Text)
	case "typing":
		if r := c.room; r != nil {
			r.peer(c).sendJSON(map[string]any{"t": "typing", "on": in.On})
		}
	case "report":
		h.report(c, in.Reason)
	case "keep":
		h.keep(c)
	case "game_invite":
		h.gameInvite(c, in.Game)
	case "game_accept":
		h.gameAccept(c)
	case "game_decline":
		h.gameDecline(c)
	case "game_move":
		h.gameMove(c, in.Data)
	case "game_quit":
		h.gameQuit(c)
	case "dm":
		h.dm(c, in)
	case "dm_typing":
		h.dmTyping(c, in)
	case "unpair":
		h.unpair(c, in.Pair)
	case "ping":
		c.sendJSON(map[string]any{"t": "pong"})
	}
}

// ---------- matching ----------

func (h *Hub) find(c *Client, in *In) {
	if h.store.Banned(c.cid, c.ip) {
		c.sendJSON(map[string]any{"t": "banned"})
		return
	}
	if c.room != nil {
		h.endRoom(c, "skip")
	}
	h.dequeue(c)
	c.region, c.same, c.hide = "", false, in.Hide
	if region.Valid(in.Region) {
		c.region, c.same = in.Region, in.Same
	}
	c.name, c.gender, c.avatar = cleanName(in.Name), cleanGender(in.Gender), cleanAvatar(in.Avatar)
	c.since = time.Now()
	for i, w := range h.queue {
		if !h.compatible(c, w, c.since) {
			continue
		}
		h.queue = append(h.queue[:i], h.queue[i+1:]...)
		w.searching = false
		h.match(w, c)
		return
	}
	c.searching = true
	h.queue = append(h.queue, c)
	c.sendJSON(map[string]any{"t": "searching"})
}

// regionOK: x accepts y if x doesn't care, or y is from x's province, or x has waited long enough.
func regionOK(x, y *Client, now time.Time) bool {
	return !x.same || x.region == y.region || now.Sub(x.since) >= RegionWait
}

func (h *Hub) compatible(a, b *Client, now time.Time) bool {
	if a == b || a.cid == b.cid || h.store.Blocked(a.cid, b.cid, b.ip) || h.store.Blocked(b.cid, a.cid, a.ip) {
		return false
	}
	return regionOK(a, b, now) && regionOK(b, a, now)
}

// matchQueue pairs up people who are waiting, e.g. once a same-province wait runs out.
func (h *Hub) matchQueue() {
	now := time.Now()
	for i := 0; i < len(h.queue); i++ {
		for j := i + 1; j < len(h.queue); j++ {
			a, b := h.queue[i], h.queue[j]
			if !h.compatible(a, b, now) {
				continue
			}
			h.queue = append(h.queue[:j], h.queue[j+1:]...)
			h.queue = append(h.queue[:i], h.queue[i+1:]...)
			a.searching, b.searching = false, false
			h.match(a, b)
			i--
			break
		}
	}
}

func (h *Hub) dequeue(c *Client) {
	if !c.searching {
		return
	}
	c.searching = false
	for i, w := range h.queue {
		if w == c {
			h.queue = append(h.queue[:i], h.queue[i+1:]...)
			return
		}
	}
}

func (h *Hub) match(a, b *Client) {
	r := &Room{id: store.NewID(), a: a, b: b, start: time.Now(), keep: map[*Client]bool{}}
	a.room, b.room = r, r
	a.sendJSON(matched(b))
	b.sendJSON(matched(a))
}

// matched is what someone learns about their new stranger: the profile the
// stranger chose on their own device. None of it is stored.
func matched(peer *Client) map[string]any {
	return map[string]any{"t": "matched", "country": peer.country, "region": shownRegion(peer), "name": peer.name, "gender": peer.gender, "avatar": peer.avatar}
}

const maxNameRunes = 40

// cleanName keeps a display name short and printable.
func cleanName(s string) string {
	var b strings.Builder
	n := 0
	for _, r := range strings.TrimSpace(s) {
		if n == maxNameRunes {
			break
		}
		if r < 0x20 || r == 0x7f || (r >= 0x200b && r <= 0x200f) || (r >= 0x202a && r <= 0x202e) {
			continue
		}
		b.WriteRune(r)
		n++
	}
	return strings.TrimSpace(b.String())
}

// avatars are the mascot moods every client ships (web/public/mascot, mobile/assets/mascot).
var avatars = map[string]bool{"vui": true, "cuoi": true, "buon": true, "ngacnhien": true, "yeu": true, "ngu": true, "gian": true, "nhay": true}

func cleanAvatar(s string) string {
	if avatars[s] {
		return s
	}
	return ""
}

func cleanGender(s string) string {
	if s == "nam" || s == "nu" {
		return s
	}
	return ""
}

func shownRegion(c *Client) string {
	if c.hide {
		return ""
	}
	return c.region
}

func (h *Hub) endRoom(c *Client, reason string) {
	r := c.room
	if r == nil {
		return
	}
	p := r.peer(c)
	r.a.room, r.b.room = nil, nil
	peerReason := reason
	if reason == "report" {
		peerReason = "leave" // never tell someone they were reported
	}
	end := time.Now()
	h.store.SaveSession(&store.SessionMeta{
		ID: r.id, Start: r.start, End: end, Seconds: int(end.Sub(r.start).Seconds()),
		Messages: r.msgs, EndedBy: reason, Games: r.games, Kept: r.kept,
	})
	p.sendJSON(map[string]any{"t": "ended", "reason": peerReason, "by": "peer"})
	c.sendJSON(map[string]any{"t": "ended", "reason": reason, "by": "you"})
}

// ---------- chat ----------

func cleanText(s string) (string, bool) {
	s = strings.TrimSpace(s)
	if s == "" || !utf8.ValidString(s) {
		return "", false
	}
	if utf8.RuneCountInString(s) > MaxTextRunes {
		s = string([]rune(s)[:MaxTextRunes])
	}
	return s, true
}

func (h *Hub) msg(c *Client, text string) {
	r := c.room
	if r == nil {
		return
	}
	text, ok := cleanText(text)
	if !ok {
		return
	}
	if !c.allow() {
		c.sendJSON(map[string]any{"t": "slow_down"})
		return
	}
	r.msgs++
	r.lines = append(r.lines, line{from: c, text: text, at: time.Now()})
	if len(r.lines) > transcriptKeep {
		r.lines = r.lines[len(r.lines)-transcriptKeep:]
	}
	r.peer(c).sendJSON(map[string]any{"t": "msg", "text": text, "ts": time.Now().UnixMilli()})
}

func (h *Hub) report(c *Client, reason string) {
	r := c.room
	if r == nil {
		return
	}
	p := r.peer(c)
	rep := &store.Report{
		ID: store.NewID(), At: time.Now(), SessionID: r.id,
		ReporterCID: c.cid, ReportedCID: p.cid, ReportedIP: p.ip, Reason: reason,
	}
	for _, l := range r.lines {
		from := "reported"
		if l.from == c {
			from = "reporter"
		}
		rep.Transcript = append(rep.Transcript, store.Line{From: from, Text: l.text, At: l.at})
	}
	h.store.SaveReport(rep)
	h.store.Block(c.cid, p.cid, p.ip)
	log.Printf("report %s: %s reported %s", rep.ID, c.cid, p.cid)
	h.endRoom(c, "report")
}

// ---------- keep in touch ----------

func (h *Hub) keep(c *Client) {
	r := c.room
	if r == nil || r.kept {
		return
	}
	r.keep[c] = true
	p := r.peer(c)
	if !r.keep[p] {
		p.sendJSON(map[string]any{"t": "keep_req"})
		c.sendJSON(map[string]any{"t": "keep_sent"})
		return
	}
	r.kept = true
	pair := h.store.CreatePair(c.cid, p.cid)
	c.pairs[pair.ID], p.pairs[pair.ID] = true, true
	msg := map[string]any{"t": "kept", "pair": pair.ID, "expires": pair.Expires.UnixMilli()}
	c.sendJSON(msg)
	p.sendJSON(msg)
}

func (h *Hub) hello(c *Client, pairs []string) {
	status := map[string]bool{}
	for _, id := range pairs {
		p := h.store.Pair(id, c.cid)
		if p == nil {
			status[id] = false
			c.sendJSON(map[string]any{"t": "unpaired", "pair": id})
			continue
		}
		c.pairs[id] = true
		other := h.byCID[p.Other(c.cid)]
		status[id] = other != nil && other.pairs[id]
	}
	c.sendJSON(map[string]any{"t": "presence_all", "online": status})
	h.notifyPresence(c, true)
}

func (h *Hub) notifyPresence(c *Client, online bool) {
	for id := range c.pairs {
		p := h.store.Pair(id, c.cid)
		if p == nil {
			continue
		}
		if o := h.byCID[p.Other(c.cid)]; o != nil && o.pairs[id] {
			o.sendJSON(map[string]any{"t": "presence", "pair": id, "online": online})
		}
	}
}

func (h *Hub) friend(c *Client, pairID string) *Client {
	if !c.pairs[pairID] {
		return nil
	}
	p := h.store.Pair(pairID, c.cid)
	if p == nil {
		return nil
	}
	o := h.byCID[p.Other(c.cid)]
	if o == nil || !o.pairs[pairID] {
		return nil
	}
	return o
}

func (h *Hub) dm(c *Client, in *In) {
	text, ok := cleanText(in.Text)
	if !ok {
		return
	}
	if !c.allow() {
		c.sendJSON(map[string]any{"t": "slow_down"})
		return
	}
	o := h.friend(c, in.Pair)
	if o == nil {
		c.sendJSON(map[string]any{"t": "dm_fail", "pair": in.Pair, "id": in.ID, "reason": "offline"})
		return
	}
	ts := time.Now().UnixMilli()
	o.sendJSON(map[string]any{"t": "dm", "pair": in.Pair, "text": text, "ts": ts, "id": in.ID})
	c.sendJSON(map[string]any{"t": "dm_ok", "pair": in.Pair, "id": in.ID, "ts": ts})
}

func (h *Hub) dmTyping(c *Client, in *In) {
	if o := h.friend(c, in.Pair); o != nil {
		o.sendJSON(map[string]any{"t": "dm_typing", "pair": in.Pair, "on": in.On})
	}
}

func (h *Hub) unpair(c *Client, id string) {
	p := h.store.DeletePair(id, c.cid)
	delete(c.pairs, id)
	if p == nil {
		return
	}
	if o := h.byCID[p.Other(c.cid)]; o != nil {
		delete(o.pairs, id)
		o.sendJSON(map[string]any{"t": "unpaired", "pair": id})
	}
}

// ---------- games ----------

func (h *Hub) gameInvite(c *Client, kind string) {
	r := c.room
	if r == nil || !game.Valid(kind) {
		return
	}
	if r.game != nil {
		r.game, r.players = nil, [2]*Client{}
	}
	r.pendingGame, r.inviter = kind, c
	r.peer(c).sendJSON(map[string]any{"t": "game_invite", "game": kind})
	c.sendJSON(map[string]any{"t": "game_invited", "game": kind})
}

func (h *Hub) gameAccept(c *Client) {
	r := c.room
	if r == nil || r.pendingGame == "" || r.inviter == c {
		return
	}
	r.game = game.New(r.pendingGame, h.rng)
	r.players = [2]*Client{r.inviter, c}
	r.games = append(r.games, r.pendingGame)
	r.pendingGame, r.inviter = "", nil
	h.pushGame(r)
}

func (h *Hub) gameDecline(c *Client) {
	r := c.room
	if r == nil || r.pendingGame == "" {
		return
	}
	r.pendingGame, r.inviter = "", nil
	r.peer(c).sendJSON(map[string]any{"t": "game_declined"})
	c.sendJSON(map[string]any{"t": "game_declined"})
}

func (h *Hub) gameMove(c *Client, data json.RawMessage) {
	r := c.room
	if r == nil || r.game == nil {
		return
	}
	idx := 0
	if r.players[1] == c {
		idx = 1
	}
	if err := r.game.Move(idx, data); err != nil {
		c.sendJSON(map[string]any{"t": "game_error", "error": err.Error()})
		return
	}
	h.pushGame(r)
}

func (h *Hub) gameQuit(c *Client) {
	r := c.room
	if r == nil || r.game == nil {
		return
	}
	r.game, r.players = nil, [2]*Client{}
	r.peer(c).sendJSON(map[string]any{"t": "game_end", "by": "peer"})
	c.sendJSON(map[string]any{"t": "game_end", "by": "you"})
}

func (h *Hub) pushGame(r *Room) {
	for i, p := range r.players {
		p.sendJSON(map[string]any{"t": "game_state", "game": r.game.Kind(), "state": r.game.State(i)})
	}
}
