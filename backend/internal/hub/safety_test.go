package hub

import (
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/nakhoa/alo1234/backend/internal/filter"
	"github.com/nakhoa/alo1234/backend/internal/store"
)

func setupHub(t *testing.T) (string, *Hub, *store.Store) {
	t.Helper()
	st, err := store.Open(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	h := New(st)
	h.Filter, _ = filter.Load("")
	srv := httptest.NewServer(h.Handler(Options{}))
	t.Cleanup(srv.Close)
	return "ws" + strings.TrimPrefix(srv.URL, "http"), h, st
}

func TestSwearWordsMaskedButReportedVerbatim(t *testing.T) {
	url, _, st := setupHub(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	pairUp(t, a, b)
	a.send(map[string]any{"t": "msg", "text": "đm chào bồ"})
	if m := a.expect("masked"); m["text"] != "** chào bồ" {
		t.Fatalf("masked: %v", m)
	}
	if m := b.expect("msg"); m["text"] != "** chào bồ" {
		t.Fatalf("peer got %v", m)
	}
	b.send(map[string]any{"t": "report", "reason": "Nói bậy"})
	b.expect("ended")
	a.expect("ended")
	reps := st.Reports(10)
	if len(reps) != 1 || reps[0].Transcript[0].Text != "đm chào bồ" {
		t.Fatalf("report transcript should keep the real text: %+v", reps)
	}
}

func TestBlockNoRematchNoStrike(t *testing.T) {
	url, _, st := setupHub(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	pairUp(t, a, b)
	a.send(map[string]any{"t": "block"})
	if m := a.expect("ended"); m["reason"] != "block" {
		t.Fatalf("ended: %v", m)
	}
	if m := b.expect("ended"); m["reason"] != "leave" {
		t.Fatalf("peer must not learn about the block: %v", m)
	}
	if !st.Blocked("aaaaaaaaaaaaaaaaaaaa", "bbbbbbbbbbbbbbbbbbbb", "") || len(st.Reports(10)) != 0 {
		t.Fatal("block should be stored without a report")
	}
	a.send(map[string]any{"t": "find"})
	a.expect("searching")
	b.send(map[string]any{"t": "find"})
	b.expect("searching") // not matched with each other
}

func TestModeratorBanKicks(t *testing.T) {
	url, h, st := setupHub(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	a.send(map[string]any{"t": "find"})
	a.expect("searching")
	st.BanKey("cid:aaaaaaaaaaaaaaaaaaaa", time.Now().Add(time.Hour), "test")
	if n := h.Kick("aaaaaaaaaaaaaaaaaaaa", ""); n != 1 {
		t.Fatalf("kicked %d", n)
	}
	a.expect("banned")
	a.send(map[string]any{"t": "find"})
	a.expect("banned")
	st.Unban("cid:aaaaaaaaaaaaaaaaaaaa")
	a.send(map[string]any{"t": "find"})
	a.expect("searching")
}

func TestSticker(t *testing.T) {
	url, _, _ := setupHub(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	pairUp(t, a, b)
	a.send(map[string]any{"t": "sticker", "id": "../../etc/passwd"})
	a.send(map[string]any{"t": "sticker", "id": "dance-siuuu"})
	if m := b.expect("sticker"); m["id"] != "dance-siuuu" {
		t.Fatalf("sticker: %v", m)
	}
}

func TestPrivateRoom(t *testing.T) {
	url, _, _ := setupHub(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	s := dial(t, url, "cccccccccccccccccccc") // a stranger searching: must not take the room
	s.send(map[string]any{"t": "find"})
	s.expect("searching")

	a.send(map[string]any{"t": "room_create"})
	code, _ := a.expect("room_code")["code"].(string)
	if len(code) != 6 {
		t.Fatalf("code %q", code)
	}
	a.send(map[string]any{"t": "room_join", "id": code})
	if m := a.expect("room_fail"); m["reason"] != "self" {
		t.Fatalf("self join: %v", m)
	}
	b.send(map[string]any{"t": "room_join", "id": "zzzzzz"})
	if m := b.expect("room_fail"); m["reason"] != "gone" {
		t.Fatalf("bad code: %v", m)
	}
	b.send(map[string]any{"t": "room_join", "id": strings.ToLower(code)})
	if m := b.expect("matched"); m["private"] != true {
		t.Fatalf("matched: %v", m)
	}
	a.expect("matched")
	a.send(map[string]any{"t": "msg", "text": "vô rồi nè"})
	b.expect("msg")
	// The code is used up.
	c := dial(t, url, "dddddddddddddddddddd")
	c.send(map[string]any{"t": "room_join", "id": code})
	if m := c.expect("room_fail"); m["reason"] != "gone" {
		t.Fatalf("reused code: %v", m)
	}
}

func TestReactions(t *testing.T) {
	url, _, _ := setupHub(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	pairUp(t, a, b)
	a.send(map[string]any{"t": "msg", "text": "hi", "id": "abc123def456"})
	if m := b.expect("msg"); m["id"] != "abc123def456" {
		t.Fatalf("id not kept: %v", m)
	}
	b.send(map[string]any{"t": "react", "id": "abc123def456", "text": "💩"}) // not allowed
	b.send(map[string]any{"t": "react", "id": "abc123def456", "text": "❤️"})
	if m := a.expect("react"); m["id"] != "abc123def456" || m["emoji"] != "❤️" {
		t.Fatalf("react: %v", m)
	}
}
