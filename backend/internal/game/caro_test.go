package game

import (
	"encoding/json"
	"math/rand"
	"testing"
)

func caroMove(t *testing.T, g *caro, p, r, c int) error {
	t.Helper()
	b, _ := json.Marshal(map[string]int{"r": r, "c": c})
	return g.Move(p, b)
}

func TestCaroFiveWins(t *testing.T) {
	g := newCaro(0)
	for i := 0; i < 4; i++ {
		if err := caroMove(t, g, 0, 7, 3+i); err != nil {
			t.Fatal(err)
		}
		if err := caroMove(t, g, 1, 0, i); err != nil {
			t.Fatal(err)
		}
	}
	if g.Winner != NoWinner {
		t.Fatal("four is not a win")
	}
	if err := caroMove(t, g, 0, 7, 7); err != nil {
		t.Fatal(err)
	}
	if g.Winner != 0 || len(g.Line) != 5 {
		t.Fatalf("winner %d line %v", g.Winner, g.Line)
	}
	if caroMove(t, g, 1, 9, 9) != ErrGameOver {
		t.Fatal("moves after the end should fail")
	}
}

func TestCaroBadMoves(t *testing.T) {
	g := newCaro(0)
	if caroMove(t, g, 1, 0, 0) != ErrNotYourTurn {
		t.Fatal("turn")
	}
	if caroMove(t, g, 0, 15, 0) != ErrBadMove || g.Move(0, json.RawMessage(`{"r":1}`)) != ErrBadMove {
		t.Fatal("bounds/missing")
	}
	_ = caroMove(t, g, 0, 3, 3)
	if caroMove(t, g, 1, 3, 3) != ErrBadMove {
		t.Fatal("occupied")
	}
}

func TestCaroBotBlocksOpenFour(t *testing.T) {
	g := newCaro(1)
	for i := 0; i < 4; i++ {
		g.Board[7][4+i] = 0 // open four for the human: (7,3) and (7,8) are free
	}
	g.Board[0][0] = 1
	g.moves = 5
	for seed := int64(0); seed < 30; seed++ {
		r, c := botCaro(g, 1, rand.New(rand.NewSource(seed)))
		if !(r == 7 && (c == 3 || c == 8)) {
			t.Fatalf("bot played %d,%d instead of blocking", r, c)
		}
	}
}

func TestCaroBotTakesWin(t *testing.T) {
	g := newCaro(1)
	for i := 0; i < 4; i++ {
		g.Board[2+i][2+i] = 1
		g.Board[10][i] = 0
	}
	g.moves = 8
	r, c := botCaro(g, 1, rand.New(rand.NewSource(1)))
	if !((r == 6 && c == 6) || (r == 1 && c == 1)) {
		t.Fatalf("bot played %d,%d instead of winning", r, c)
	}
}
