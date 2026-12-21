package game

import (
	"math/rand"
	"testing"
)

// The bot plays both sides of every game it knows until the game ends.
func TestBotFinishesGames(t *testing.T) {
	rng := rand.New(rand.NewSource(1))
	for _, kind := range []string{TicTacToe, ConnectFour, DoanSo, Caro} {
		for n := 0; n < 50; n++ {
			g := New(kind, rng)
			for i := 0; ; i++ {
				if i > 200 {
					t.Fatalf("%s never ended", kind)
				}
				moved := false
				for p := 0; p < 2; p++ {
					if mv, ok := BotMove(g, p, rng); ok {
						if err := g.Move(p, mv); err != nil {
							t.Fatalf("%s: bot made a bad move %s: %v", kind, mv, err)
						}
						moved = true
					}
				}
				if !moved {
					break
				}
			}
		}
	}
	for _, kind := range []string{RockPaper, WouldRather} {
		g := New(kind, rng)
		for i := 0; i < 10; i++ {
			for p := 0; p < 2; p++ {
				mv, ok := BotMove(g, p, rng)
				if !ok {
					t.Fatalf("%s: bot should choose", kind)
				}
				if err := g.Move(p, mv); err != nil {
					t.Fatal(err)
				}
			}
		}
	}
}

func TestBotBlocksTTT(t *testing.T) {
	blocked := 0
	for seed := int64(0); seed < 100; seed++ {
		g := newTTT(1)
		g.Board = [9]int{0, 0, -1, -1, 1, -1, -1, -1, -1}
		if botTTT(g, 1, rand.New(rand.NewSource(seed))) == 2 {
			blocked++
		}
	}
	if blocked < 70 {
		t.Fatalf("blocked only %d/100", blocked)
	}
}

// Two muffins play bắn tàu to the end; every shot must be legal and the game must finish.
func TestBotTauFinishes(t *testing.T) {
	rng := rand.New(rand.NewSource(3))
	for n := 0; n < 30; n++ {
		g := New(Tau, rng).(*tau)
		for i := 0; ; i++ {
			if i > 300 {
				t.Fatal("bắn tàu never ended")
			}
			moved := false
			for p := 0; p < 2; p++ {
				if mv, ok := BotMove(g, p, rng); ok {
					if err := g.Move(p, mv); err != nil {
						t.Fatalf("bad bot move %s: %v", mv, err)
					}
					moved = true
				}
			}
			if !moved {
				break
			}
		}
		if g.Winner != 0 && g.Winner != 1 {
			t.Fatalf("winner %d", g.Winner)
		}
	}
}
