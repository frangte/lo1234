package game

import (
	"encoding/json"
	"fmt"
	"math/rand"
	"testing"
)

func TestConnectFourVerticalWin(t *testing.T) {
	g := newC4(0)
	for _, col := range []int{0, 1, 0, 1, 0, 1, 0} {
		if err := g.Move(g.Turn, json.RawMessage(fmt.Sprintf(`{"col":%d}`, col))); err != nil {
			t.Fatal(err)
		}
	}
	if g.Winner != 0 || len(g.Line) != 4 {
		t.Fatalf("winner=%d line=%v", g.Winner, g.Line)
	}
	if g.Move(1, json.RawMessage(`{"col":2}`)) != ErrGameOver {
		t.Fatal("expected game over")
	}
}

func TestTTTRejectsWrongTurn(t *testing.T) {
	g := newTTT(0)
	if g.Move(1, json.RawMessage(`{"cell":0}`)) != ErrNotYourTurn {
		t.Fatal("expected not your turn")
	}
	_ = g.Move(0, json.RawMessage(`{"cell":0}`))
	if g.Move(1, json.RawMessage(`{"cell":0}`)) != ErrBadMove {
		t.Fatal("expected bad move on taken cell")
	}
}

func TestWYRHidesPeerChoice(t *testing.T) {
	g := newWYR(rand.New(rand.NewSource(1)))
	_ = g.Move(0, json.RawMessage(`{"choice":"a"}`))
	s := g.State(1).(map[string]any)
	if s["myChoice"] != "" || s["peerChose"] != true || s["last"] != (*wyrReveal)(nil) {
		t.Fatalf("leaked state: %v", s)
	}
	_ = g.Move(1, json.RawMessage(`{"choice":"a"}`))
	if g.Same != 1 || g.Last == nil {
		t.Fatal("reveal failed")
	}
}
