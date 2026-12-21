package game

import (
	"encoding/json"
	"math/rand"
)

// ---------- Caro 15×15: five (or more) in a row wins ----------

const caroN = 15

type caro struct {
	Board  [caroN][caroN]int
	Turn   int
	Winner int
	Line   [][2]int
	Last   [2]int
	moves  int
}

func newCaro(first int) *caro {
	g := &caro{Turn: first, Winner: NoWinner, Last: [2]int{-1, -1}}
	for r := range g.Board {
		for c := range g.Board[r] {
			g.Board[r][c] = -1
		}
	}
	return g
}

func (g *caro) Kind() string { return Caro }

func (g *caro) Move(p int, data json.RawMessage) error {
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	if p != g.Turn {
		return ErrNotYourTurn
	}
	var m struct {
		R *int `json:"r"`
		C *int `json:"c"`
	}
	if err := json.Unmarshal(data, &m); err != nil || m.R == nil || m.C == nil {
		return ErrBadMove
	}
	r, c := *m.R, *m.C
	if r < 0 || r >= caroN || c < 0 || c >= caroN || g.Board[r][c] != -1 {
		return ErrBadMove
	}
	g.Board[r][c] = p
	g.Last = [2]int{r, c}
	g.moves++
	if line := g.findLine(r, c, p); line != nil {
		g.Winner, g.Line = p, line
		return nil
	}
	if g.moves == caroN*caroN {
		g.Winner = Draw
		return nil
	}
	g.Turn = 1 - p
	return nil
}

func caroIn(r, c int) bool { return r >= 0 && r < caroN && c >= 0 && c < caroN }

var caroDirs = [4][2]int{{0, 1}, {1, 0}, {1, 1}, {1, -1}}

// findLine returns the 5+ stones in a row through (r, c), or nil.
func (g *caro) findLine(r, c, p int) [][2]int {
	for _, d := range caroDirs {
		line := [][2]int{{r, c}}
		for _, s := range []int{1, -1} {
			rr, cc := r+d[0]*s, c+d[1]*s
			for caroIn(rr, cc) && g.Board[rr][cc] == p {
				line = append(line, [2]int{rr, cc})
				rr, cc = rr+d[0]*s, cc+d[1]*s
			}
		}
		if len(line) >= 5 {
			return line
		}
	}
	return nil
}

func (g *caro) State(p int) any {
	return map[string]any{"board": g.Board, "turn": g.Turn, "winner": g.Winner, "line": g.Line, "last": g.Last, "you": p}
}

// ---------- the muffin's caro ----------

// caroShape scores a run of n stones with `open` free ends (0–2).
func caroShape(n, open int) float64 {
	switch {
	case n >= 5:
		return 1e6
	case open == 0:
		return 0
	case n == 4 && open == 2:
		return 5e4
	case n == 4:
		return 4e3
	case n == 3 && open == 2:
		return 2e3
	case n == 3:
		return 150
	case n == 2 && open == 2:
		return 120
	case n == 2:
		return 15
	}
	return float64(open)
}

// caroValue is how good it is for player p to have a stone on the empty (r, c).
func (g *caro) caroValue(r, c, p int) float64 {
	total := 0.0
	for _, d := range caroDirs {
		n, open := 1, 0
		for _, s := range []int{1, -1} {
			rr, cc := r+d[0]*s, c+d[1]*s
			for caroIn(rr, cc) && g.Board[rr][cc] == p {
				n++
				rr, cc = rr+d[0]*s, cc+d[1]*s
			}
			if caroIn(rr, cc) && g.Board[rr][cc] == -1 {
				open++
			}
		}
		total += caroShape(n, open)
	}
	return total
}

func botCaro(g *caro, p int, rng *rand.Rand) (int, int) {
	if g.moves == 0 {
		return caroN / 2, caroN / 2
	}
	type cand struct {
		r, c  int
		score float64
	}
	var cands []cand
	for r := 0; r < caroN; r++ {
		for c := 0; c < caroN; c++ {
			if g.Board[r][c] != -1 || !g.nearStone(r, c) {
				continue
			}
			s := g.caroValue(r, c, p) + 0.9*g.caroValue(r, c, 1-p) + rng.Float64()*8
			cands = append(cands, cand{r, c, s})
		}
	}
	// Best first; now and then take the 2nd or 3rd best so the muffin can be beaten.
	for i := 0; i < len(cands) && i < 3; i++ {
		for j := i + 1; j < len(cands); j++ {
			if cands[j].score > cands[i].score {
				cands[i], cands[j] = cands[j], cands[i]
			}
		}
	}
	pick := 0
	if len(cands) > 1 && cands[0].score < 1e4 && rng.Float64() < 0.25 {
		pick = 1 + rng.Intn(min(2, len(cands)-1))
	}
	return cands[pick].r, cands[pick].c
}

// nearStone reports whether any stone is within 2 cells of (r, c).
func (g *caro) nearStone(r, c int) bool {
	for dr := -2; dr <= 2; dr++ {
		for dc := -2; dc <= 2; dc++ {
			if caroIn(r+dr, c+dc) && g.Board[r+dr][c+dc] != -1 {
				return true
			}
		}
	}
	return false
}
