package hub

import (
	"math/rand"
	"testing"
	"time"
)

func pairUp(t *testing.T, a, b *tc) {
	t.Helper()
	a.send(map[string]any{"t": "find"})
	a.expect("searching")
	b.send(map[string]any{"t": "find"})
	b.expect("matched")
	a.expect("matched")
}

// Both say "muốn tám tiếp" after the chat ended, then one invites the other back.
func TestKeepAfterEndThenCallAgain(t *testing.T) {
	url, _ := setup(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	pairUp(t, a, b)

	a.send(map[string]any{"t": "leave"})
	a.expect("ended")
	b.expect("ended")

	a.send(map[string]any{"t": "keep"})
	a.expect("keep_sent")
	b.expect("keep_req")
	b.send(map[string]any{"t": "keep"})
	kb := b.expect("kept")
	ka := a.expect("kept")
	pair, _ := ka["pair"].(string)
	if pair == "" || kb["pair"] != pair || ka["late"] != false {
		t.Fatalf("kept: %v %v", ka, kb)
	}

	// b waits in the queue; a calls; b accepts and they're back together.
	b.send(map[string]any{"t": "find"})
	b.expect("searching")
	a.send(map[string]any{"t": "call", "pair": pair})
	a.expect("call_sent")
	if m := b.expect("call"); m["pair"] != pair {
		t.Fatalf("call: %v", m)
	}
	b.send(map[string]any{"t": "call_accept", "pair": pair})
	if m := b.expect("matched"); m["pair"] != pair {
		t.Fatalf("matched: %v", m)
	}
	if m := a.expect("matched"); m["pair"] != pair {
		t.Fatalf("matched: %v", m)
	}
	a.send(map[string]any{"t": "msg", "text": "lại gặp nhau rồi"})
	b.expect("msg")

	// Calling while busy fails; accepting a stale call fails.
	b.send(map[string]any{"t": "call_accept", "pair": pair})
	if m := b.expect("call_fail"); m["reason"] != "gone" {
		t.Fatalf("call_fail: %v", m)
	}
}

func TestKeepExpires(t *testing.T) {
	old := KeepAfter
	KeepAfter = 50 * time.Millisecond
	defer func() { KeepAfter = old }()
	url, _ := setup(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	pairUp(t, a, b)
	a.send(map[string]any{"t": "leave"})
	a.expect("ended")
	b.expect("ended")
	time.Sleep(80 * time.Millisecond)
	a.send(map[string]any{"t": "keep"})
	a.send(map[string]any{"t": "ping"})
	a.expect("pong") // nothing came back for the late "keep"
}

func TestSoloGameThenMatch(t *testing.T) {
	oldDelay := BotDelay
	BotDelay = func(*rand.Rand) time.Duration { return time.Millisecond }
	defer func() { BotDelay = oldDelay }()
	url, _ := setup(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	a.send(map[string]any{"t": "find"})
	a.expect("searching")
	a.send(map[string]any{"t": "solo_start", "game": "rps"})
	if m := a.expect("game_state"); m["solo"] != true || m["game"] != "rps" {
		t.Fatalf("solo state: %v", m)
	}
	a.expect("game_state") // the muffin picks
	a.send(map[string]any{"t": "solo_move", "data": map[string]any{"choice": "rock"}})
	st := a.expect("game_state")["state"].(map[string]any)
	if st["last"] == nil {
		t.Fatalf("round not revealed: %v", st)
	}

	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	b.send(map[string]any{"t": "find"})
	b.expect("matched")
	for {
		m := a.expect2()
		if m["t"] == "solo_end" {
			if m["reason"] != "matched" {
				t.Fatalf("solo_end: %v", m)
			}
			break
		}
	}
	a.expect("matched")
}

// expect2 returns the next message that isn't an "online" tick or a game state.
func (c *tc) expect2() map[string]any {
	c.t.Helper()
	_ = c.conn.SetReadDeadline(time.Now().Add(2 * time.Second))
	for {
		var m map[string]any
		if err := c.conn.ReadJSON(&m); err != nil {
			c.t.Fatal(err)
		}
		if m["t"] != "online" && m["t"] != "game_state" {
			return m
		}
	}
}

func TestBotPlaysEveryGameToTheEnd(t *testing.T) {
	// Covered in package game; here just make sure a whole ttt game finishes.
	oldDelay := BotDelay
	BotDelay = func(*rand.Rand) time.Duration { return time.Millisecond }
	defer func() { BotDelay = oldDelay }()
	url, _ := setup(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	a.send(map[string]any{"t": "solo_start", "game": "ttt"})
	for i := 0; i < 20; i++ {
		s := a.expect("game_state")["state"].(map[string]any)
		if s["winner"].(float64) != -1 {
			return
		}
		if s["turn"].(float64) != 0 {
			continue
		}
		for c, v := range s["board"].([]any) {
			if v.(float64) == -1 {
				a.send(map[string]any{"t": "solo_move", "data": map[string]any{"cell": c}})
				break
			}
		}
	}
	t.Fatal("game never ended")
}
