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

	"github.com/nakhoa/alo1234/backend/internal/filter"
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

// KeepAfter is how long after a chat ends the two people can still both press
// "muốn tám tiếp" and become friends.
var KeepAfter = 2 * time.Minute

// CallWait is how long a "rủ tám lại" invite to a friend stays open.
var CallWait = 45 * time.Second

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

	pair  string    // set when two friends were put back together ("rủ tám lại")
	ended time.Time // when the chat ended; "keep" still works for a short while after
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
	invites map[string]*Client // private room code -> the person waiting in it

	// Filter masks swear words in chat and DMs (nil = off).
	Filter *filter.Filter
}

func New(s *store.Store) *Hub {
	h := &Hub{
		store:   s,
		rng:     rand.New(rand.NewSource(time.Now().UnixNano())),
		clients: map[*Client]bool{},
		byCID:   map[string]*Client{},
		invites: map[string]*Client{},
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
	h.dropCall(c)
	h.roomCancel(c)
	c.solo = nil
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
		h.endSolo(c, "cancel")
	case "leave":
		h.endRoom(c, "leave")
	case "msg":
		h.msg(c, in.Text, in.ID)
	case "react":
		h.react(c, in.ID, in.Text)
	case "typing":
		if r := c.room; r != nil {
			r.peer(c).sendJSON(map[string]any{"t": "typing", "on": in.On})
		}
	case "report":
		h.report(c, in.Reason)
	case "block":
		h.block(c)
	case "sticker":
		h.sticker(c, in.ID, in.Text)
	case "room_create":
		h.roomCreate(c)
	case "room_join":
		h.roomJoin(c, in.ID)
	case "room_cancel":
		h.roomCancel(c)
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
	case "call":
		h.call(c, in.Pair)
	case "call_accept":
		h.callAccept(c, in.Pair)
	case "call_decline":
		h.callDecline(c, in.Pair)
	case "call_cancel":
		h.callCancel(c)
	case "solo_start":
		h.soloStart(c, in.Game)
	case "solo_move":
		h.soloMove(c, in.Data)
	case "solo_quit":
		h.soloQuit(c)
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
	h.roomCancel(c)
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
		h.match(w, c, "")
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
			h.match(a, b, "")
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

// match puts a and b in a new chat. pair is set when they are friends who
// agreed to chat again; they don't need to "keep" each other then.
func (h *Hub) match(a, b *Client, pair string) {
	h.matchRoom(a, b, pair, false)
}

func (h *Hub) matchRoom(a, b *Client, pair string, private bool) {
	r := &Room{id: store.NewID(), a: a, b: b, start: time.Now(), keep: map[*Client]bool{}, pair: pair, kept: pair != ""}
	for _, x := range []*Client{a, b} {
		h.endSolo(x, "matched")
		h.dropCall(x)
		x.room = r
	}
	for _, x := range []*Client{a, b} {
		h.roomCancel(x)
	}
	ma, mb := matched(b, pair), matched(a, pair)
	if private {
		ma["private"], mb["private"] = true, true
	}
	a.sendJSON(ma)
	b.sendJSON(mb)
}

// ---------- private rooms ("phòng riêng"): one person makes a link, a friend opens it ----------

// RoomWait is how long a private room code stays open.
var RoomWait = 30 * time.Minute

const roomAlphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789" // no 0/O, 1/I/L

func (h *Hub) roomCreate(c *Client) {
	if c.room != nil {
		return
	}
	if h.store.Banned(c.cid, c.ip) {
		c.sendJSON(map[string]any{"t": "banned"})
		return
	}
	h.roomCancel(c)
	h.dequeue(c)
	var code string
	for {
		b := make([]byte, 6)
		for i := range b {
			b[i] = roomAlphabet[h.rng.Intn(len(roomAlphabet))]
		}
		if code = string(b); h.invites[code] == nil {
			break
		}
	}
	h.invites[code] = c
	c.inviteCode, c.inviteAt = code, time.Now()
	c.sendJSON(map[string]any{"t": "room_code", "code": code, "expires": time.Now().Add(RoomWait).UnixMilli()})
}

func (h *Hub) roomJoin(c *Client, code string) {
	code = strings.ToUpper(strings.TrimSpace(code))
	fail := func(reason string) { c.sendJSON(map[string]any{"t": "room_fail", "reason": reason}) }
	if h.store.Banned(c.cid, c.ip) {
		c.sendJSON(map[string]any{"t": "banned"})
		return
	}
	host := h.invites[code]
	switch {
	case host == nil || !h.clients[host] || time.Since(host.inviteAt) > RoomWait:
		fail("gone")
	case host == c || host.cid == c.cid:
		fail("self")
	case host.room != nil:
		fail("busy")
	case h.store.Blocked(host.cid, c.cid, c.ip) || h.store.Blocked(c.cid, host.cid, host.ip):
		fail("gone") // don't say they were blocked
	default:
		if c.room != nil {
			h.endRoom(c, "skip")
		}
		h.dequeue(host)
		h.dequeue(c)
		h.matchRoom(host, c, "", true)
	}
}

func (h *Hub) roomCancel(c *Client) {
	if c.inviteCode == "" {
		return
	}
	if h.invites[c.inviteCode] == c {
		delete(h.invites, c.inviteCode)
	}
	c.inviteCode = ""
}

// matched is what someone learns about their new stranger: the profile the
// stranger chose on their own device. None of it is stored.
func matched(peer *Client, pair string) map[string]any {
	m := map[string]any{"t": "matched", "country": peer.country, "region": shownRegion(peer), "name": peer.name, "gender": peer.gender, "avatar": peer.avatar}
	if pair != "" {
		m["pair"] = pair
	}
	return m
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
	r.ended = time.Now()
	r.a.lastRoom, r.b.lastRoom = r, r
	peerReason := reason
	if reason == "report" || reason == "block" {
		peerReason = "leave" // never tell someone they were reported or blocked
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

// msgID keeps the sender's message id (so reactions can point at it) if it looks sane, else makes one.
func msgID(id string) string {
	if n := len(id); n >= 8 && n <= 32 {
		ok := true
		for _, r := range id {
			if !(r >= '0' && r <= '9' || r >= 'a' && r <= 'z' || r >= 'A' && r <= 'Z' || r == '-' || r == '_') {
				ok = false
				break
			}
		}
		if ok {
			return id
		}
	}
	return store.NewID()
}

// Reactions people can put on a message ("" takes theirs off).
var Reactions = map[string]bool{"": true, "❤️": true, "😂": true, "😮": true, "😢": true, "👍": true, "😡": true}

func (h *Hub) react(c *Client, id, emoji string) {
	r := c.room
	if r == nil || !Reactions[emoji] || msgID(id) != id {
		return
	}
	if !c.allow() {
		return
	}
	r.peer(c).sendJSON(map[string]any{"t": "react", "id": id, "emoji": emoji})
}

func (h *Hub) msg(c *Client, text, id string) {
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
	// The transcript keeps what was really typed (for reports); the peer gets the masked text.
	shown, masked := h.Filter.Clean(text)
	if masked {
		c.sendJSON(map[string]any{"t": "masked", "text": shown})
	}
	r.msgs++
	r.lines = append(r.lines, line{from: c, text: text, at: time.Now()})
	if len(r.lines) > transcriptKeep {
		r.lines = r.lines[len(r.lines)-transcriptKeep:]
	}
	r.peer(c).sendJSON(map[string]any{"t": "msg", "text": shown, "ts": time.Now().UnixMilli(), "id": msgID(id)})
}

// Stickers are the muffin's Lottie animations (web/public/lottie, mobile/assets/lottie).
var Stickers = map[string]bool{
	"vui": true, "cuoi": true, "yeu": true, "buon": true, "gian": true, "ngacnhien": true, "ngu": true, "nhay": true,
	"cho": true, "win": true, "lose": true,
	"dance-floss": true, "dance-lac": true, "dance-moonwalk": true, "dance-quay": true, "dance-siuuu": true,
}

func (h *Hub) sticker(c *Client, id, lineID string) {
	r := c.room
	if r == nil || !Stickers[id] {
		return
	}
	if !c.allow() {
		c.sendJSON(map[string]any{"t": "slow_down"})
		return
	}
	r.msgs++
	r.lines = append(r.lines, line{from: c, text: "[sticker " + id + "]", at: time.Now()})
	if len(r.lines) > transcriptKeep {
		r.lines = r.lines[len(r.lines)-transcriptKeep:]
	}
	r.peer(c).sendJSON(map[string]any{"t": "sticker", "id": id, "ts": time.Now().UnixMilli(), "line": msgID(lineID)})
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

// block is "chặn" without a report: end the chat, never match these two again,
// and if they were bồ quen, they aren't any more. No strike, nothing sent to moderators.
func (h *Hub) block(c *Client) {
	r := c.room
	if r == nil {
		return
	}
	p := r.peer(c)
	h.store.BlockOnly(c.cid, p.cid, p.ip)
	if r.pair != "" {
		h.unpair(c, r.pair)
	}
	h.endRoom(c, "block")
}

// Kick disconnects everyone matching a banned device id or IP right away
// (a moderator just banned them). They see the "banned" screen.
func (h *Hub) Kick(cid, ip string) int {
	h.mu.Lock()
	defer h.mu.Unlock()
	n := 0
	for c := range h.clients {
		if (cid != "" && c.cid == cid) || (ip != "" && c.ip == ip) {
			h.dequeue(c)
			h.endRoom(c, "leave")
			h.endSolo(c, "quit")
			c.sendJSON(map[string]any{"t": "banned"})
			n++
		}
	}
	return n
}

// ---------- keep in touch ----------

// keepRoom is the chat "keep" applies to: the current one, or the one that
// just ended (for KeepAfter), so people can still say yes on the end screen.
func (h *Hub) keepRoom(c *Client) *Room {
	if c.room != nil {
		return c.room
	}
	if r := c.lastRoom; r != nil && time.Since(r.ended) < KeepAfter {
		return r
	}
	return nil
}

func (h *Hub) keep(c *Client) {
	r := h.keepRoom(c)
	if r == nil || r.kept {
		return
	}
	p := r.peer(c)
	if !h.clients[p] {
		c.sendJSON(map[string]any{"t": "keep_fail"})
		return
	}
	r.keep[c] = true
	if !r.keep[p] {
		if p.room == nil || p.room == r {
			p.sendJSON(map[string]any{"t": "keep_req"})
		}
		c.sendJSON(map[string]any{"t": "keep_sent"})
		return
	}
	r.kept = true
	pair := h.store.CreatePair(c.cid, p.cid)
	c.pairs[pair.ID], p.pairs[pair.ID] = true, true
	for _, x := range []*Client{c, p} {
		// late: x is already chatting with someone else, so this chat isn't on screen.
		late := x.room != nil && x.room != r
		x.sendJSON(map[string]any{"t": "kept", "pair": pair.ID, "expires": pair.Expires.UnixMilli(), "late": late})
	}
}

// ---------- chat again with a friend ("rủ tám lại") ----------

func (h *Hub) call(c *Client, pairID string) {
	if c.room != nil {
		return
	}
	o := h.friend(c, pairID)
	if o == nil {
		c.sendJSON(map[string]any{"t": "call_fail", "pair": pairID, "reason": "offline"})
		return
	}
	if o.room != nil {
		c.sendJSON(map[string]any{"t": "call_fail", "pair": pairID, "reason": "busy"})
		return
	}
	h.dropCall(c)
	c.calling, c.callAt = pairID, time.Now()
	o.sendJSON(map[string]any{"t": "call", "pair": pairID})
	c.sendJSON(map[string]any{"t": "call_sent", "pair": pairID})
}

func (h *Hub) callAccept(c *Client, pairID string) {
	o := h.friend(c, pairID)
	if o == nil || o.calling != pairID || time.Since(o.callAt) > CallWait || o.room != nil || c.room != nil {
		c.sendJSON(map[string]any{"t": "call_fail", "pair": pairID, "reason": "gone"})
		return
	}
	o.calling = ""
	h.dequeue(o)
	h.dequeue(c)
	h.match(o, c, pairID)
}

func (h *Hub) callDecline(c *Client, pairID string) {
	if o := h.friend(c, pairID); o != nil && o.calling == pairID {
		o.calling = ""
		o.sendJSON(map[string]any{"t": "call_declined", "pair": pairID})
	}
}

func (h *Hub) callCancel(c *Client) { h.dropCall(c) }

// dropCall withdraws c's open invite, if any.
func (h *Hub) dropCall(c *Client) {
	if c.calling == "" {
		return
	}
	if o := h.friend(c, c.calling); o != nil {
		o.sendJSON(map[string]any{"t": "call_cancel", "pair": c.calling})
	}
	c.calling = ""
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
	shown, masked := h.Filter.Clean(text)
	if masked {
		c.sendJSON(map[string]any{"t": "masked", "text": shown})
	}
	o.sendJSON(map[string]any{"t": "dm", "pair": in.Pair, "text": shown, "ts": ts, "id": in.ID})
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

// ---------- playing with the muffin while waiting ----------

func (h *Hub) soloStart(c *Client, kind string) {
	if c.room != nil || !game.BotCan(kind) {
		return
	}
	c.solo = game.New(kind, h.rng)
	h.pushSolo(c)
	h.botLater(c)
}

func (h *Hub) soloMove(c *Client, data json.RawMessage) {
	if c.solo == nil {
		return
	}
	if err := c.solo.Move(0, data); err != nil {
		c.sendJSON(map[string]any{"t": "game_error", "error": err.Error()})
		return
	}
	h.pushSolo(c)
	h.botLater(c)
}

func (h *Hub) soloQuit(c *Client) {
	if c.solo != nil {
		c.solo = nil
		c.sendJSON(map[string]any{"t": "solo_end", "reason": "quit"})
	}
}

func (h *Hub) endSolo(c *Client, reason string) {
	if c.solo != nil {
		c.solo = nil
		c.sendJSON(map[string]any{"t": "solo_end", "reason": reason})
	}
}

func (h *Hub) pushSolo(c *Client) {
	c.sendJSON(map[string]any{"t": "game_state", "game": c.solo.Kind(), "state": c.solo.State(0), "solo": true})
}

// BotDelay is how long the muffin "thinks" before a move.
var BotDelay = func(rng *rand.Rand) time.Duration {
	return 600*time.Millisecond + time.Duration(rng.Intn(700))*time.Millisecond
}

// botLater lets the muffin (player 1) move after a short pause, if it has to.
func (h *Hub) botLater(c *Client) {
	g := c.solo
	if _, ok := game.BotMove(g, 1, h.rng); !ok {
		return
	}
	time.AfterFunc(BotDelay(h.rng), func() {
		h.mu.Lock()
		defer h.mu.Unlock()
		if c.solo != g || !h.clients[c] {
			return
		}
		mv, ok := game.BotMove(g, 1, h.rng)
		if !ok || g.Move(1, mv) != nil {
			return
		}
		h.pushSolo(c)
		h.botLater(c)
	})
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
