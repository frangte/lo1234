package hub

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/gorilla/websocket"
	"github.com/nakhoa/alo1234/backend/internal/store"
)

type tc struct {
	t    *testing.T
	conn *websocket.Conn
}

func dial(t *testing.T, url, cid string) *tc {
	t.Helper()
	c, _, err := websocket.DefaultDialer.Dial(url+"?cid="+cid, nil)
	if err != nil {
		t.Fatal(err)
	}
	x := &tc{t, c}
	x.expect("welcome")
	return x
}

func (c *tc) send(v map[string]any) {
	if err := c.conn.WriteJSON(v); err != nil {
		c.t.Fatal(err)
	}
}

// expect reads until a message of type typ arrives (skipping "online" ticks).
func (c *tc) expect(typ string) map[string]any {
	c.t.Helper()
	_ = c.conn.SetReadDeadline(time.Now().Add(2 * time.Second))
	for {
		var m map[string]any
		if err := c.conn.ReadJSON(&m); err != nil {
			c.t.Fatalf("waiting for %q: %v", typ, err)
		}
		if m["t"] == typ {
			return m
		}
		if m["t"] == "online" || (typ == "matched" && m["t"] == "searching") {
			continue
		}
		c.t.Fatalf("want %q, got %v", typ, m)
	}
}

func setup(t *testing.T) (string, *store.Store) {
	st, err := store.Open(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	h := New(st)
	srv := httptest.NewServer(h.Handler(Options{}))
	t.Cleanup(srv.Close)
	return "ws" + strings.TrimPrefix(srv.URL, "http"), st
}

func TestChatGameKeepReport(t *testing.T) {
	url, st := setup(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")

	a.send(map[string]any{"t": "find"})
	a.expect("searching")
	b.send(map[string]any{"t": "find"})
	b.expect("matched")
	a.expect("matched")

	a.send(map[string]any{"t": "typing", "on": true})
	b.expect("typing")
	a.send(map[string]any{"t": "msg", "text": "  alo alo  "})
	if m := b.expect("msg"); m["text"] != "alo alo" {
		t.Fatalf("text = %v", m["text"])
	}

	// Tic-tac-toe
	a.send(map[string]any{"t": "game_invite", "game": "ttt"})
	a.expect("game_invited")
	b.expect("game_invite")
	b.send(map[string]any{"t": "game_accept"})
	sa := a.expect("game_state")["state"].(map[string]any)
	b.expect("game_state")
	first := a
	second := b
	if sa["turn"].(float64) != 0 { // a is player 0
		first, second = b, a
	}
	moves := []int{0, 3, 1, 4, 2} // first player wins on top row
	for i, cell := range moves {
		p := first
		if i%2 == 1 {
			p = second
		}
		p.send(map[string]any{"t": "game_move", "data": map[string]any{"cell": cell}})
		sa = a.expect("game_state")["state"].(map[string]any)
		b.expect("game_state")
	}
	if sa["winner"].(float64) == -1 {
		t.Fatal("expected a winner")
	}

	// Rock paper scissors
	a.send(map[string]any{"t": "game_invite", "game": "rps"})
	a.expect("game_invited")
	b.expect("game_invite")
	b.send(map[string]any{"t": "game_accept"})
	a.expect("game_state")
	b.expect("game_state")
	a.send(map[string]any{"t": "game_move", "data": map[string]any{"choice": "rock"}})
	if s := b.expect("game_state")["state"].(map[string]any); s["peerChose"] != true {
		t.Fatal("peer should have chosen")
	}
	a.expect("game_state")
	b.send(map[string]any{"t": "game_move", "data": map[string]any{"choice": "scissors"}})
	s := a.expect("game_state")["state"].(map[string]any)
	b.expect("game_state")
	if s["score"].([]any)[0].(float64) != 1 {
		t.Fatalf("score %v", s["score"])
	}

	// Keep in touch
	a.send(map[string]any{"t": "keep"})
	a.expect("keep_sent")
	b.expect("keep_req")
	b.send(map[string]any{"t": "keep"})
	pair := b.expect("kept")["pair"].(string)
	a.expect("kept")

	// Report -> both kicked, never matched again
	a.send(map[string]any{"t": "report", "reason": "spam"})
	if m := b.expect("ended"); m["reason"] != "leave" {
		t.Fatalf("reported user must not learn about report: %v", m)
	}
	a.expect("ended")
	if r := st.Reports(10); len(r) != 1 || len(r[0].Transcript) != 1 {
		t.Fatalf("report not saved with transcript: %+v", r)
	}
	if s := st.Sessions(10); len(s) != 1 || s[0].Messages != 1 || !s[0].Kept {
		t.Fatalf("session meta: %+v", s)
	}
	a.send(map[string]any{"t": "find"})
	a.expect("searching")
	b.send(map[string]any{"t": "find"})
	b.expect("searching") // not matched with a

	// Friend DM still works between the pair (b is in the queue, that's fine)
	a.send(map[string]any{"t": "hello", "pairs": []string{pair}})
	a.expect("presence_all")
	b.expect("presence")
	b.send(map[string]any{"t": "hello", "pairs": []string{pair}})
	if m := b.expect("presence_all"); m["online"].(map[string]any)[pair] != true {
		t.Fatalf("friend should be online: %v", m)
	}
	a.expect("presence")
	b.send(map[string]any{"t": "dm", "pair": pair, "text": "hi bạn", "id": "m1"})
	b.expect("dm_ok")
	if m := a.expect("dm"); m["text"] != "hi bạn" {
		t.Fatalf("dm %v", m)
	}

	// A third person gets matched with b
	c := dial(t, url, "cccccccccccccccccccc")
	c.send(map[string]any{"t": "find"})
	c.expect("matched")
	b.expect("matched")
	c.conn.Close()
	if m := b.expect("ended"); m["reason"] != "disconnect" {
		t.Fatalf("got %v", m)
	}
}

func TestOriginCheck(t *testing.T) {
	st, _ := store.Open(t.TempDir())
	srv := httptest.NewServer(New(st).Handler(Options{AllowedOrigins: []string{"https://lo1234.tinymap.live"}}))
	defer srv.Close()
	url := "ws" + strings.TrimPrefix(srv.URL, "http") + "?cid=oooooooooooooooooooo"
	for origin, ok := range map[string]bool{"": true, "https://lo1234.tinymap.live": true, "https://evil.example": false} {
		h := http.Header{}
		if origin != "" {
			h.Set("Origin", origin)
		}
		c, _, err := websocket.DefaultDialer.Dial(url, h)
		if (err == nil) != ok {
			t.Errorf("origin %q: connected=%v want %v", origin, err == nil, ok)
		}
		if c != nil {
			c.Close()
		}
	}
}
