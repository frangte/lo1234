package game

import (
	"encoding/json"
	"math/rand"
	"testing"
)

func mv(t *testing.T, g Game, p int, js string) error {
	t.Helper()
	return g.Move(p, json.RawMessage(js))
}

func TestNoiTu(t *testing.T) {
	g := newNoiTu(rand.New(rand.NewSource(1)))
	g.Words, g.used, g.Turn = []string{"con mèo"}, map[string]bool{"con mèo": true}, 0
	if mv(t, g, 1, `{"word":"mèo con"}`) != ErrNotYourTurn {
		t.Fatal("turn")
	}
	if mv(t, g, 0, `{"word":"mèo"}`) != ErrWordFormat || mv(t, g, 0, `{"word":"mèo 123"}`) != ErrWordFormat {
		t.Fatal("format")
	}
	if mv(t, g, 0, `{"word":"chó mèo"}`) != ErrWordChain {
		t.Fatal("chain")
	}
	if err := mv(t, g, 0, `{"word":"  Mèo   Con "}`); err != nil {
		t.Fatal(err)
	}
	if mv(t, g, 1, `{"word":"con mèo"}`) != ErrWordUsed {
		t.Fatal("used")
	}
	if err := mv(t, g, 1, `{"giveup":true}`); err != nil || g.Winner != 0 || g.Score[0] != 1 {
		t.Fatalf("giveup: %v %d", err, g.Winner)
	}
	if err := mv(t, g, 0, `{"next":true}`); err != nil || g.Winner != NoWinner || g.Turn != 1 || g.Round != 2 {
		t.Fatal("next round")
	}
	if s := g.State(0).(map[string]any); s["need"] == "" {
		t.Fatal("need")
	}
}

func TestDoanSo(t *testing.T) {
	g := newDoanSo(rand.New(rand.NewSource(2)))
	g.secret, g.Turn = 42, 0
	if s := g.State(0).(map[string]any); s["secret"] != nil {
		t.Fatal("secret leaked")
	}
	_ = mv(t, g, 0, `{"n":50}`)
	if g.Hi != 49 || g.Turn != 1 {
		t.Fatalf("down: %+v", g)
	}
	if mv(t, g, 1, `{"n":60}`) != ErrBadMove {
		t.Fatal("out of range")
	}
	_ = mv(t, g, 1, `{"n":10}`)
	if g.Lo != 11 {
		t.Fatal("up")
	}
	_ = mv(t, g, 0, `{"n":42}`)
	if g.Winner != 0 || g.Score[0] != 1 || g.State(1).(map[string]any)["secret"] != 42 {
		t.Fatal("hit")
	}
}

func TestNhanh(t *testing.T) {
	g := newNhanh(rand.New(rand.NewSource(3)))
	for i := 0; i < 3; i++ {
		r := g.Round
		_ = mv(t, g, 0, `{"round":`+itoa(r)+`,"ms":250}`)
		if s := g.State(1).(map[string]any); s["peerTapped"] != true {
			t.Fatal("peer tapped")
		}
		_ = mv(t, g, 1, `{"round":`+itoa(r)+`,"early":true}`)
		if g.Last.Winner != 0 {
			t.Fatalf("round %d winner %d", i, g.Last.Winner)
		}
	}
	if g.Winner != 0 || g.Score[0] != 3 {
		t.Fatalf("match: %d %v", g.Winner, g.Score)
	}
	if mv(t, g, 0, `{"round":4,"ms":200}`) != ErrGameOver {
		t.Fatal("over")
	}
}

func itoa(n int) string { b, _ := json.Marshal(n); return string(b) }
