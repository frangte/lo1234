package game

import (
	"encoding/json"
	"math/rand"
)

// ---------- Bắn tàu (battleship) ----------
//
// 8x8 sea, ships of length 4, 3, 2, 2 placed at random by the server (players
// can reshuffle until they press ready). Players take turns firing; a hit
// earns another shot. Sinking every ship wins.

const tauSize = 8

var tauShips = []int{4, 3, 2, 2}

type tauShot struct {
	By     int    `json:"by"`
	Cell   int    `json:"cell"`
	Result string `json:"result"` // "miss" | "hit" | "sunk"
}

type tau struct {
	rng    *rand.Rand
	Ships  [2][][]int                 // per player, cells of each ship
	owner  [2][tauSize * tauSize]int  // ship index at cell, -1 water
	shots  [2][tauSize * tauSize]bool // cells of player p's sea that were fired at
	Ready  [2]bool
	Turn   int
	Winner int
	Last   *tauShot
}

func newTau(rng *rand.Rand) *tau {
	g := &tau{rng: rng, Winner: NoWinner, Turn: rng.Intn(2)}
	g.place(0)
	g.place(1)
	return g
}

func (g *tau) Kind() string { return Tau }

// place puts p's ships at random, not touching each other (not even diagonally).
func (g *tau) place(p int) {
	for {
		var own [tauSize * tauSize]int
		for i := range own {
			own[i] = -1
		}
		ships := make([][]int, 0, len(tauShips))
		ok := true
		for si, n := range tauShips {
			placed := false
			for try := 0; try < 200 && !placed; try++ {
				horiz := g.rng.Intn(2) == 0
				r, c := g.rng.Intn(tauSize), g.rng.Intn(tauSize)
				if horiz && c+n > tauSize || !horiz && r+n > tauSize {
					continue
				}
				cells := make([]int, n)
				free := true
				for k := 0; k < n && free; k++ {
					rr, cc := r, c+k
					if !horiz {
						rr, cc = r+k, c
					}
					cells[k] = rr*tauSize + cc
					for dr := -1; dr <= 1; dr++ {
						for dc := -1; dc <= 1; dc++ {
							nr, nc := rr+dr, cc+dc
							if nr >= 0 && nr < tauSize && nc >= 0 && nc < tauSize && own[nr*tauSize+nc] != -1 {
								free = false
							}
						}
					}
				}
				if free {
					for _, x := range cells {
						own[x] = si
					}
					ships = append(ships, cells)
					placed = true
				}
			}
			if !placed {
				ok = false
				break
			}
		}
		if ok {
			g.owner[p], g.Ships[p] = own, ships
			return
		}
	}
}

func (g *tau) sunk(p, ship int) bool {
	for _, x := range g.Ships[p][ship] {
		if !g.shots[p][x] {
			return false
		}
	}
	return true
}

func (g *tau) Move(p int, data json.RawMessage) error {
	var m struct {
		Shuffle bool `json:"shuffle"`
		Ready   bool `json:"ready"`
		Cell    *int `json:"cell"`
	}
	if err := json.Unmarshal(data, &m); err != nil {
		return ErrBadMove
	}
	playing := g.Ready[0] && g.Ready[1]
	switch {
	case m.Shuffle:
		if g.Ready[p] {
			return ErrBadMove
		}
		g.place(p)
		return nil
	case m.Ready:
		g.Ready[p] = true
		return nil
	case m.Cell != nil:
		if g.Winner != NoWinner {
			return ErrGameOver
		}
		if !playing {
			return ErrBadMove
		}
		if p != g.Turn {
			return ErrNotYourTurn
		}
		x, foe := *m.Cell, 1-p
		if x < 0 || x >= tauSize*tauSize || g.shots[foe][x] {
			return ErrBadMove
		}
		g.shots[foe][x] = true
		shot := &tauShot{By: p, Cell: x, Result: "miss"}
		if s := g.owner[foe][x]; s >= 0 {
			shot.Result = "hit"
			if g.sunk(foe, s) {
				shot.Result = "sunk"
				all := true
				for i := range g.Ships[foe] {
					if !g.sunk(foe, i) {
						all = false
					}
				}
				if all {
					g.Winner = p
				}
			}
		} else {
			g.Turn = foe // a miss passes the turn; a hit shoots again
		}
		g.Last = shot
		return nil
	}
	return ErrBadMove
}

// sea describes one board as a string per cell: "" water, "s" ship, "x" hit, "o" miss, "k" sunk ship.
func (g *tau) sea(owner int, showShips bool) []string {
	out := make([]string, tauSize*tauSize)
	for x := range out {
		s := g.owner[owner][x]
		switch {
		case g.shots[owner][x] && s >= 0 && g.sunk(owner, s):
			out[x] = "k"
		case g.shots[owner][x] && s >= 0:
			out[x] = "x"
		case g.shots[owner][x]:
			out[x] = "o"
		case s >= 0 && showShips:
			out[x] = "s"
		}
	}
	return out
}

func (g *tau) State(p int) any {
	foe := 1 - p
	left := 0
	for i := range g.Ships[foe] {
		if !g.sunk(foe, i) {
			left++
		}
	}
	return map[string]any{
		"size": tauSize, "mine": g.sea(p, true), "theirs": g.sea(foe, g.Winner != NoWinner),
		"ready": g.Ready[p], "peerReady": g.Ready[foe], "playing": g.Ready[0] && g.Ready[1],
		"turn": g.Turn, "winner": g.Winner, "last": g.Last, "left": left, "ships": len(tauShips), "you": p,
	}
}
