package game

import (
	"encoding/json"
	"errors"
	"math/rand"
	"strings"
	"unicode"
)

// Errors a player should see (the client maps the code to a message).
var (
	ErrWordFormat = errors.New("word_format") // not two syllables of letters
	ErrWordChain  = errors.New("word_chain")  // doesn't start with the previous word's last syllable
	ErrWordUsed   = errors.New("word_used")   // already said in this round
)

// ---------- Nối từ (word chain) ----------
//
// Players take turns saying a two-syllable word whose first syllable is the
// last syllable of the previous word. Whoever gives up loses the round.

var noiTuStart = []string{
	"con mèo", "bánh mì", "trà sữa", "học sinh", "mùa hè", "cà phê", "bạn bè", "xe máy",
	"hoa hồng", "ngôi sao", "mặt trời", "biển xanh", "cơm tấm", "nhà văn", "áo dài", "phở bò",
	"bầu trời", "người yêu", "quả cam", "ăn sáng", "đi chơi", "học bài", "trái tim", "sinh nhật",
	"ngày mai", "con đường", "mưa rào", "hạt dẻ", "giấc mơ", "bông hoa", "thành phố", "điện thoại",
}

type noiTu struct {
	rng    *rand.Rand
	Words  []string
	By     []int // -1 = the starting word
	used   map[string]bool
	Turn   int
	Winner int // round winner: -1 playing, 0/1
	Score  [2]int
	Round  int
}

func newNoiTu(rng *rand.Rand) *noiTu {
	g := &noiTu{rng: rng}
	g.newRound(rng.Intn(2))
	return g
}

func (g *noiTu) newRound(first int) {
	w := noiTuStart[g.rng.Intn(len(noiTuStart))]
	g.Words, g.By, g.used = []string{w}, []int{-1}, map[string]bool{w: true}
	g.Turn, g.Winner = first, NoWinner
	g.Round++
}

func (g *noiTu) Kind() string { return NoiTu }

// cleanWord lowercases and checks for exactly two syllables made of letters.
func cleanWord(s string) (string, bool) {
	f := strings.Fields(strings.ToLower(s))
	if len(f) != 2 {
		return "", false
	}
	for _, w := range f {
		if len([]rune(w)) > 8 {
			return "", false
		}
		for _, r := range w {
			if !unicode.IsLetter(r) && !unicode.Is(unicode.Mn, r) {
				return "", false
			}
		}
	}
	return f[0] + " " + f[1], true
}

func lastSyllable(w string) string { return w[strings.LastIndex(w, " ")+1:] }

func (g *noiTu) Move(p int, data json.RawMessage) error {
	var m struct {
		Word   string `json:"word"`
		GiveUp bool   `json:"giveup"`
		Next   bool   `json:"next"`
	}
	if err := json.Unmarshal(data, &m); err != nil {
		return ErrBadMove
	}
	if m.Next {
		if g.Winner == NoWinner {
			return ErrBadMove
		}
		g.newRound(1 - g.Winner) // the loser starts the next round
		return nil
	}
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	if p != g.Turn {
		return ErrNotYourTurn
	}
	if m.GiveUp {
		g.Winner = 1 - p
		g.Score[g.Winner]++
		return nil
	}
	w, ok := cleanWord(m.Word)
	if !ok {
		return ErrWordFormat
	}
	if w[:strings.Index(w, " ")] != lastSyllable(g.Words[len(g.Words)-1]) {
		return ErrWordChain
	}
	if g.used[w] {
		return ErrWordUsed
	}
	g.used[w] = true
	g.Words = append(g.Words, w)
	g.By = append(g.By, p)
	g.Turn = 1 - p
	return nil
}

func (g *noiTu) State(p int) any {
	from := 0
	if len(g.Words) > 12 {
		from = len(g.Words) - 12
	}
	return map[string]any{
		"words": g.Words[from:], "by": g.By[from:], "count": len(g.Words) - 1,
		"need": lastSyllable(g.Words[len(g.Words)-1]),
		"turn": g.Turn, "winner": g.Winner, "score": g.Score, "round": g.Round, "you": p,
	}
}

// ---------- Đoán số (guess the number) ----------
//
// The server hides a number from 1 to 100; players take turns guessing and
// learn "higher" or "lower". Whoever hits it wins the round.

type guess struct {
	By   int    `json:"by"`
	N    int    `json:"n"`
	Hint string `json:"hint"` // "up" | "down" | "hit"
}

type doanSo struct {
	rng     *rand.Rand
	secret  int
	Lo, Hi  int
	Turn    int
	Winner  int
	Score   [2]int
	Round   int
	Guesses []guess
}

func newDoanSo(rng *rand.Rand) *doanSo {
	g := &doanSo{rng: rng}
	g.newRound(rng.Intn(2))
	return g
}

func (g *doanSo) newRound(first int) {
	g.secret = 1 + g.rng.Intn(100)
	g.Lo, g.Hi, g.Turn, g.Winner, g.Guesses = 1, 100, first, NoWinner, []guess{}
	g.Round++
}

func (g *doanSo) Kind() string { return DoanSo }

func (g *doanSo) Move(p int, data json.RawMessage) error {
	var m struct {
		N    int  `json:"n"`
		Next bool `json:"next"`
	}
	if err := json.Unmarshal(data, &m); err != nil {
		return ErrBadMove
	}
	if m.Next {
		if g.Winner == NoWinner {
			return ErrBadMove
		}
		g.newRound(1 - g.Winner)
		return nil
	}
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	if p != g.Turn {
		return ErrNotYourTurn
	}
	if m.N < g.Lo || m.N > g.Hi {
		return ErrBadMove
	}
	gs := guess{By: p, N: m.N}
	switch {
	case m.N < g.secret:
		gs.Hint, g.Lo = "up", m.N+1
	case m.N > g.secret:
		gs.Hint, g.Hi = "down", m.N-1
	default:
		gs.Hint, g.Winner = "hit", p
		g.Score[p]++
	}
	g.Guesses = append(g.Guesses, gs)
	if g.Winner == NoWinner {
		g.Turn = 1 - p
	}
	return nil
}

func (g *doanSo) State(p int) any {
	s := map[string]any{
		"lo": g.Lo, "hi": g.Hi, "turn": g.Turn, "winner": g.Winner, "score": g.Score,
		"round": g.Round, "guesses": g.Guesses, "you": p,
	}
	if g.Winner != NoWinner {
		s["secret"] = g.secret
	}
	return s
}

// ---------- Ai nhanh hơn (reaction) ----------
//
// Each round the server picks a random wait; both clients turn green after it
// and report how fast the player tapped (measured on the device). Tapping
// before green loses the round. First to 3 wins.

const nhanhTarget = 3

type nhanhRound struct {
	Ms     [2]int `json:"ms"` // -1 = tapped too early
	Winner int    `json:"winner"`
}

type nhanh struct {
	rng     *rand.Rand
	Round   int
	Delay   int // ms to wait before "go", sent to both
	Pending [2]*int
	Score   [2]int
	Last    *nhanhRound
	Winner  int
}

func newNhanh(rng *rand.Rand) *nhanh {
	g := &nhanh{rng: rng, Winner: NoWinner}
	g.newRound()
	return g
}

func (g *nhanh) newRound() {
	g.Round++
	g.Delay = 1800 + g.rng.Intn(3200)
	g.Pending = [2]*int{}
}

func (g *nhanh) Kind() string { return Nhanh }

func (g *nhanh) Move(p int, data json.RawMessage) error {
	if g.Winner != NoWinner {
		return ErrGameOver
	}
	var m struct {
		Round int  `json:"round"`
		Ms    int  `json:"ms"`
		Early bool `json:"early"`
	}
	if err := json.Unmarshal(data, &m); err != nil || m.Round != g.Round || g.Pending[p] != nil {
		return ErrBadMove
	}
	ms := m.Ms
	if m.Early {
		ms = -1
	} else if ms < 60 || ms > 10000 { // faster than a human: treat as early
		ms = -1
	}
	g.Pending[p] = &ms
	if g.Pending[0] == nil || g.Pending[1] == nil {
		return nil
	}
	a, b := *g.Pending[0], *g.Pending[1]
	r := &nhanhRound{Ms: [2]int{a, b}, Winner: Draw}
	switch {
	case a < 0 && b < 0:
	case a < 0:
		r.Winner = 1
	case b < 0:
		r.Winner = 0
	case a < b:
		r.Winner = 0
	case b < a:
		r.Winner = 1
	}
	if r.Winner != Draw {
		g.Score[r.Winner]++
		if g.Score[r.Winner] >= nhanhTarget {
			g.Winner = r.Winner
		}
	}
	g.Last = r
	if g.Winner == NoWinner {
		g.newRound()
	}
	return nil
}

func (g *nhanh) State(p int) any {
	return map[string]any{
		"round": g.Round, "delay": g.Delay, "score": g.Score, "target": nhanhTarget,
		"tapped": g.Pending[p] != nil, "peerTapped": g.Pending[1-p] != nil,
		"last": g.Last, "winner": g.Winner, "you": p,
	}
}
