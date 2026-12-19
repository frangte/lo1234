package game

import "encoding/json"

// ---------- Tic-tac-toe (cờ ca-rô 3x3) ----------

type ttt struct {
	Board  [9]int `json:"board"` // -1 empty, 0/1 player
	Turn   int    `json:"turn"`
	Winner int    `json:"winner"` // -1 none, 0/1, 2 draw
	Line   []int  `json:"line,omitempty"`
}

func newTTT(first int) *ttt {
	g := &ttt{Turn: first, Winner: NoWinner}
	for i := range g.Board {
		g.Board[i] = -1
	}
	return g
}

func (g *ttt) Kind() string { return TicTacToe }

var tttLines = [][3]int{{0, 1, 2}, {3, 4, 5}, {6, 7, 8}, {0, 3, 6}, {1, 4, 7}, {2, 5, 8}, {0, 4, 8}, {2, 4, 6}}

func (g *ttt) Move(p int, data json.RawMessage) error {
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	if p != g.Turn {
		return ErrNotYourTurn
	}
	var m struct {
		Cell int `json:"cell"`
	}
	if err := json.Unmarshal(data, &m); err != nil || m.Cell < 0 || m.Cell > 8 || g.Board[m.Cell] != -1 {
		return ErrBadMove
	}
	g.Board[m.Cell] = p
	for _, l := range tttLines {
		if g.Board[l[0]] == p && g.Board[l[1]] == p && g.Board[l[2]] == p {
			g.Winner, g.Line = p, l[:]
			return nil
		}
	}
	full := true
	for _, v := range g.Board {
		if v == -1 {
			full = false
		}
	}
	if full {
		g.Winner = Draw
		return nil
	}
	g.Turn = 1 - p
	return nil
}

func (g *ttt) State(p int) any {
	return map[string]any{"board": g.Board, "turn": g.Turn, "winner": g.Winner, "line": g.Line, "you": p}
}

// ---------- Connect four (thả 4) ----------

const c4Rows, c4Cols = 6, 7

type c4 struct {
	Board  [c4Rows][c4Cols]int
	Turn   int
	Winner int
	Line   [][2]int
	Last   [2]int
}

func newC4(first int) *c4 {
	g := &c4{Turn: first, Winner: NoWinner, Last: [2]int{-1, -1}}
	for r := range g.Board {
		for c := range g.Board[r] {
			g.Board[r][c] = -1
		}
	}
	return g
}

func (g *c4) Kind() string { return ConnectFour }

func (g *c4) Move(p int, data json.RawMessage) error {
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	if p != g.Turn {
		return ErrNotYourTurn
	}
	var m struct {
		Col int `json:"col"`
	}
	if err := json.Unmarshal(data, &m); err != nil || m.Col < 0 || m.Col >= c4Cols {
		return ErrBadMove
	}
	row := -1
	for r := c4Rows - 1; r >= 0; r-- {
		if g.Board[r][m.Col] == -1 {
			row = r
			break
		}
	}
	if row == -1 {
		return ErrBadMove
	}
	g.Board[row][m.Col] = p
	g.Last = [2]int{row, m.Col}
	if line := g.findLine(row, m.Col, p); line != nil {
		g.Winner, g.Line = p, line
		return nil
	}
	full := true
	for c := 0; c < c4Cols; c++ {
		if g.Board[0][c] == -1 {
			full = false
		}
	}
	if full {
		g.Winner = Draw
		return nil
	}
	g.Turn = 1 - p
	return nil
}

func (g *c4) findLine(r, c, p int) [][2]int {
	dirs := [][2]int{{0, 1}, {1, 0}, {1, 1}, {1, -1}}
	for _, d := range dirs {
		line := [][2]int{{r, c}}
		for _, s := range []int{1, -1} {
			rr, cc := r+d[0]*s, c+d[1]*s
			for rr >= 0 && rr < c4Rows && cc >= 0 && cc < c4Cols && g.Board[rr][cc] == p {
				line = append(line, [2]int{rr, cc})
				rr, cc = rr+d[0]*s, cc+d[1]*s
			}
		}
		if len(line) >= 4 {
			return line
		}
	}
	return nil
}

func (g *c4) State(p int) any {
	return map[string]any{"board": g.Board, "turn": g.Turn, "winner": g.Winner, "line": g.Line, "last": g.Last, "you": p}
}
