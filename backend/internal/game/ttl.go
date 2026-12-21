package game

import (
	"encoding/json"
	"strings"
	"unicode/utf8"
)

// ---------- Hai thật một xạo (two truths and a lie) ----------
//
// Each player writes three things about themselves, one of them made up, and
// marks which. Once both have written, each guesses which of the other's three
// is the lie. Guess right and the other didn't: you win; both or neither: draw.

// Clean lets the server run game text through the swear filter (set by main).
var Clean = func(s string) string { return s }

const ttlMaxRunes = 120

type ttl struct {
	Say    [2][]string
	Lie    [2]int
	Guess  [2]int
	Winner int
}

func newTTL() *ttl { return &ttl{Guess: [2]int{-1, -1}, Winner: NoWinner} }

func (g *ttl) Kind() string { return HaiThat }

func (g *ttl) Move(p int, data json.RawMessage) error {
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	var m struct {
		Say   []string `json:"say"`
		Lie   *int     `json:"lie"`
		Guess *int     `json:"guess"`
	}
	if err := json.Unmarshal(data, &m); err != nil {
		return ErrBadMove
	}
	switch {
	case m.Say != nil:
		if g.Say[p] != nil || len(m.Say) != 3 || m.Lie == nil || *m.Lie < 0 || *m.Lie > 2 {
			return ErrBadMove
		}
		out := make([]string, 3)
		for i, s := range m.Say {
			s = strings.Join(strings.Fields(s), " ")
			if s == "" || !utf8.ValidString(s) || utf8.RuneCountInString(s) > ttlMaxRunes {
				return ErrBadMove
			}
			out[i] = Clean(s)
		}
		g.Say[p], g.Lie[p] = out, *m.Lie
		return nil
	case m.Guess != nil:
		if g.Say[0] == nil || g.Say[1] == nil || g.Guess[p] != -1 || *m.Guess < 0 || *m.Guess > 2 {
			return ErrBadMove
		}
		g.Guess[p] = *m.Guess
		if g.Guess[1-p] == -1 {
			return nil
		}
		right0, right1 := g.Guess[0] == g.Lie[1], g.Guess[1] == g.Lie[0]
		switch {
		case right0 && !right1:
			g.Winner = 0
		case right1 && !right0:
			g.Winner = 1
		default:
			g.Winner = Draw
		}
		return nil
	}
	return ErrBadMove
}

func (g *ttl) State(p int) any {
	q := 1 - p
	both := g.Say[0] != nil && g.Say[1] != nil
	done := g.Winner != NoWinner
	st := map[string]any{
		"phase":       map[bool]string{true: "guess", false: "write"}[both],
		"you":         p,
		"mine":        g.Say[p],
		"myLie":       -1,
		"peerWrote":   g.Say[q] != nil,
		"myGuess":     g.Guess[p],
		"peerGuessed": g.Guess[q] != -1,
		"winner":      g.Winner,
	}
	if g.Say[p] != nil {
		st["myLie"] = g.Lie[p]
	}
	if both {
		st["theirs"] = g.Say[q]
	}
	if done {
		st["phase"] = "done"
		st["theirLie"] = g.Lie[q]
		st["peerGuess"] = g.Guess[q]
	}
	return st
}
