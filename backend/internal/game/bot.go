package game

import (
	"encoding/json"
	"math/rand"
)

// The muffin bot: someone waiting for a match can play against it. It plays
// as a normal player, so the games stay exactly the same; it just isn't very
// good on purpose (a waiting screen should be fun, not humbling).

// BotCan reports whether the muffin knows how to play kind.
func BotCan(kind string) bool {
	switch kind {
	case TicTacToe, ConnectFour, RockPaper, WouldRather, DoanSo, Caro, Tau:
		return true
	}
	return false
}

// BotMove returns the bot's next move as player p, or ok=false when the bot
// has nothing to do right now (not its turn, already chose, game over).
func BotMove(g Game, p int, rng *rand.Rand) (json.RawMessage, bool) {
	var m any
	switch g := g.(type) {
	case *ttt:
		if g.Winner != NoWinner || g.Turn != p {
			return nil, false
		}
		m = map[string]int{"cell": botTTT(g, p, rng)}
	case *c4:
		if g.Winner != NoWinner || g.Turn != p {
			return nil, false
		}
		m = map[string]int{"col": botC4(g, p, rng)}
	case *caro:
		if g.Winner != NoWinner || g.Turn != p {
			return nil, false
		}
		r, c := botCaro(g, p, rng)
		m = map[string]int{"r": r, "c": c}
	case *tau:
		switch {
		case g.Winner != NoWinner:
			return nil, false
		case !g.Ready[p]:
			m = map[string]bool{"ready": true} // the muffin keeps the ships it was dealt
		case g.Ready[1-p] && g.Turn == p:
			m = map[string]int{"cell": botTau(g, p, rng)}
		default:
			return nil, false
		}
	case *rps:
		if g.Pending[p] != "" {
			return nil, false
		}
		m = map[string]string{"choice": []string{"rock", "paper", "scissors"}[rng.Intn(3)]}
	case *wyr:
		if g.Pending[p] != "" {
			return nil, false
		}
		m = map[string]string{"choice": []string{"a", "b"}[rng.Intn(2)]}
	case *doanSo:
		if g.Winner != NoWinner || g.Turn != p {
			return nil, false
		}
		n := g.Lo + (g.Hi-g.Lo)/2
		if span := (g.Hi - g.Lo) / 4; span > 0 {
			n += rng.Intn(2*span+1) - span
		}
		m = map[string]int{"n": n}
	default:
		return nil, false
	}
	b, _ := json.Marshal(m)
	return b, true
}

func botTTT(g *ttt, p int, rng *rand.Rand) int {
	var empty []int
	for i, v := range g.Board {
		if v == -1 {
			empty = append(empty, i)
		}
	}
	if rng.Float64() < 0.2 {
		return empty[rng.Intn(len(empty))]
	}
	// Win if possible, else block.
	for _, who := range []int{p, 1 - p} {
		for _, l := range tttLines {
			n, free := 0, -1
			for _, i := range l {
				switch g.Board[i] {
				case who:
					n++
				case -1:
					free = i
				}
			}
			if n == 2 && free >= 0 {
				return free
			}
		}
	}
	if g.Board[4] == -1 {
		return 4
	}
	return empty[rng.Intn(len(empty))]
}

func (g *c4) dropRow(col int) int {
	for r := c4Rows - 1; r >= 0; r-- {
		if g.Board[r][col] == -1 {
			return r
		}
	}
	return -1
}

// wins reports whether player who would connect four by dropping in col.
func (g *c4) wins(col, who int) bool {
	r := g.dropRow(col)
	if r < 0 {
		return false
	}
	g.Board[r][col] = who
	ok := g.findLine(r, col, who) != nil
	g.Board[r][col] = -1
	return ok
}

func botC4(g *c4, p int, rng *rand.Rand) int {
	var cols []int
	for c := 0; c < c4Cols; c++ {
		if g.dropRow(c) >= 0 {
			cols = append(cols, c)
		}
	}
	if rng.Float64() < 0.15 {
		return cols[rng.Intn(len(cols))]
	}
	for _, who := range []int{p, 1 - p} {
		for _, c := range cols {
			if g.wins(c, who) {
				return c
			}
		}
	}
	best, bestScore := cols[0], -1e9
	for _, c := range cols {
		score := 3.5 - abs(float64(c)-3) + rng.Float64()*1.5 // like the middle, a bit randomly
		// Don't hand the other player a win on top of our piece.
		r := g.dropRow(c)
		g.Board[r][c] = p
		if g.wins(c, 1-p) {
			score -= 10
		}
		g.Board[r][c] = -1
		if score > bestScore {
			best, bestScore = c, score
		}
	}
	return best
}

func abs(x float64) float64 {
	if x < 0 {
		return -x
	}
	return x
}
