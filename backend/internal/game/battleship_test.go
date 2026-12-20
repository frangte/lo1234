package game

import (
	"math/rand"
	"testing"
)

func TestTau(t *testing.T) {
	g := newTau(rand.New(rand.NewSource(7)))
	for p := 0; p < 2; p++ {
		n := 0
		for _, s := range g.owner[p] {
			if s >= 0 {
				n++
			}
		}
		if n != 11 {
			t.Fatalf("player %d has %d ship cells", p, n)
		}
	}
	if s := g.State(1).(map[string]any); s["theirs"].([]string)[g.Ships[0][0][0]] != "" {
		t.Fatal("enemy ships leaked")
	}
	if mv(t, g, g.Turn, `{"cell":0}`) != ErrBadMove {
		t.Fatal("fired before ready")
	}
	_ = mv(t, g, 0, `{"shuffle":true}`)
	_ = mv(t, g, 0, `{"ready":true}`)
	if mv(t, g, 0, `{"shuffle":true}`) != ErrBadMove {
		t.Fatal("shuffle after ready")
	}
	_ = mv(t, g, 1, `{"ready":true}`)
	shooter := g.Turn
	foe := 1 - shooter
	// sink everything without missing: the turn stays with the shooter
	for _, ship := range g.Ships[foe] {
		for _, x := range ship {
			if err := mv(t, g, shooter, `{"cell":`+itoa(x)+`}`); err != nil {
				t.Fatal(err)
			}
		}
	}
	if g.Winner != shooter || g.Last.Result != "sunk" {
		t.Fatalf("winner %d last %+v", g.Winner, g.Last)
	}
	if s := g.State(foe).(map[string]any); s["theirs"].([]string)[g.Ships[shooter][0][0]] != "s" {
		t.Fatal("ships revealed at the end")
	}
}

func TestTauMissPassesTurn(t *testing.T) {
	g := newTau(rand.New(rand.NewSource(8)))
	g.Ready = [2]bool{true, true}
	p := g.Turn
	water := -1
	for x, s := range g.owner[1-p] {
		if s < 0 {
			water = x
			break
		}
	}
	_ = mv(t, g, p, `{"cell":`+itoa(water)+`}`)
	if g.Turn != 1-p || g.Last.Result != "miss" {
		t.Fatal("miss should pass the turn")
	}
	if mv(t, g, p, `{"cell":0}`) != ErrNotYourTurn {
		t.Fatal("turn should have passed")
	}
}
