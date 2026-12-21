package game

import (
	"encoding/json"
	"testing"
)

func ttlMove(g *ttl, p int, v any) error {
	b, _ := json.Marshal(v)
	return g.Move(p, b)
}

func TestTTL(t *testing.T) {
	g := newTTL()
	if ttlMove(g, 0, map[string]any{"guess": 1}) != ErrBadMove {
		t.Fatal("can't guess before both wrote")
	}
	if ttlMove(g, 0, map[string]any{"say": []string{"a", "", "c"}, "lie": 0}) != ErrBadMove {
		t.Fatal("empty line")
	}
	if err := ttlMove(g, 0, map[string]any{"say": []string{"Mình nuôi mèo", "Mình  biết bơi", "Mình từng lên TV"}, "lie": 2}); err != nil {
		t.Fatal(err)
	}
	if s := g.State(1).(map[string]any); s["theirs"] != nil || s["peerWrote"] != true {
		t.Fatalf("peer's lines must stay hidden until both wrote: %v", s)
	}
	if err := ttlMove(g, 1, map[string]any{"say": []string{"x", "y", "z"}, "lie": 0}); err != nil {
		t.Fatal(err)
	}
	if g.Say[0][1] != "Mình biết bơi" {
		t.Fatalf("spaces not tidied: %q", g.Say[0][1])
	}
	if s := g.State(1).(map[string]any); s["theirLie"] != nil {
		t.Fatal("the lie must stay hidden until both guessed")
	}
	_ = ttlMove(g, 0, map[string]any{"guess": 0}) // right: 1's lie is 0
	_ = ttlMove(g, 1, map[string]any{"guess": 1}) // wrong: 0's lie is 2
	if g.Winner != 0 {
		t.Fatalf("winner %d", g.Winner)
	}
	if s := g.State(1).(map[string]any); s["theirLie"] != 2 || s["peerGuess"] != 0 || s["phase"] != "done" {
		t.Fatalf("reveal: %v", s)
	}
}
