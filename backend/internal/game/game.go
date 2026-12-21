// Package game implements the small two-player games that strangers can play
// inside a chat. Every game is server-authoritative: clients send moves, the
// server validates them and pushes the resulting state to both players.
package game

import (
	"encoding/json"
	"errors"
	"math/rand"
)

// Kinds of games supported.
const (
	TicTacToe   = "ttt"
	ConnectFour = "c4"
	RockPaper   = "rps"
	WouldRather = "wyr"
	NoiTu       = "noitu"
	DoanSo      = "doanso"
	Nhanh       = "nhanh"
	Tau         = "tau"
	Caro        = "caro" // 15×15, five in a row
	HaiThat     = "ttl"  // hai thật một xạo
)

var (
	ErrNotYourTurn = errors.New("not your turn")
	ErrBadMove     = errors.New("invalid move")
	ErrGameOver    = errors.New("game is over")
)

// Game is a two-player game. Player indexes are 0 and 1.
type Game interface {
	Kind() string
	Move(player int, data json.RawMessage) error
	// State returns the view of the game for the given player.
	State(player int) any
}

// Valid reports whether kind is a supported game.
func Valid(kind string) bool {
	switch kind {
	case TicTacToe, ConnectFour, RockPaper, WouldRather, NoiTu, DoanSo, Nhanh, Tau, Caro, HaiThat:
		return true
	}
	return false
}

// New creates a game of the given kind. rng decides who starts.
func New(kind string, rng *rand.Rand) Game {
	switch kind {
	case TicTacToe:
		return newTTT(rng.Intn(2))
	case ConnectFour:
		return newC4(rng.Intn(2))
	case RockPaper:
		return newRPS()
	case WouldRather:
		return newWYR(rng)
	case NoiTu:
		return newNoiTu(rng)
	case DoanSo:
		return newDoanSo(rng)
	case Nhanh:
		return newNhanh(rng)
	case Tau:
		return newTau(rng)
	case Caro:
		return newCaro(rng.Intn(2))
	case HaiThat:
		return newTTL()
	}
	return nil
}

// Result values used by turn based games.
const (
	NoWinner = -1
	Draw     = 2
)
