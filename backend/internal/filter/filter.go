// Package filter masks swear words in chat messages with "*".
// The word list lives in badwords.json (or BADWORDS_FILE).
package filter

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"unicode"
)

//go:embed badwords.json
var builtin []byte

type Filter struct {
	words   map[string]bool // whole words, lowercased
	phrases [][]rune        // lowercased, single spaces
}

// Load reads path, or the built-in list when path is empty.
func Load(path string) (*Filter, error) {
	data := builtin
	if path != "" {
		b, err := os.ReadFile(path)
		if err != nil {
			return nil, err
		}
		data = b
	}
	var raw struct {
		Tu    []string `json:"tu"`
		CumTu []string `json:"cum_tu"`
	}
	if err := json.Unmarshal(data, &raw); err != nil {
		return nil, fmt.Errorf("badwords: %w", err)
	}
	f := &Filter{words: map[string]bool{}}
	for _, w := range raw.Tu {
		if w = strings.ToLower(strings.TrimSpace(w)); w != "" {
			f.words[w] = true
		}
	}
	for _, p := range raw.CumTu {
		if p = strings.Join(strings.Fields(strings.ToLower(p)), " "); p != "" {
			f.phrases = append(f.phrases, []rune(p))
		}
	}
	return f, nil
}

func isWordRune(r rune) bool { return unicode.IsLetter(r) || unicode.IsDigit(r) || r == '!' }

// Clean returns text with bad words replaced by "*" (one per letter), and
// whether anything was masked. A nil Filter changes nothing.
func (f *Filter) Clean(text string) (string, bool) {
	if f == nil {
		return text, false
	}
	src := []rune(text)
	low := make([]rune, len(src))
	for i, r := range src {
		low[i] = unicode.ToLower(r)
	}
	mask := make([]bool, len(src))
	hit := false

	// Phrases: match with any run of spaces between words, on word boundaries.
	for _, p := range f.phrases {
		for i := 0; i < len(low); i++ {
			if i > 0 && isWordRune(low[i-1]) {
				continue
			}
			j, k := i, 0
			for k < len(p) && j < len(low) {
				if p[k] == ' ' {
					if low[j] != ' ' {
						break
					}
					for j < len(low) && low[j] == ' ' {
						j++
					}
					k++
					continue
				}
				if low[j] != p[k] {
					break
				}
				j++
				k++
			}
			if k == len(p) && (j == len(low) || !isWordRune(low[j])) {
				for x := i; x < j; x++ {
					if low[x] != ' ' {
						mask[x] = true
					}
				}
				hit = true
			}
		}
	}

	// Single words.
	for i := 0; i < len(low); {
		if !isWordRune(low[i]) {
			i++
			continue
		}
		j := i
		for j < len(low) && isWordRune(low[j]) {
			j++
		}
		if f.words[string(low[i:j])] || f.words[strings.TrimRight(string(low[i:j]), "!")] {
			for x := i; x < j; x++ {
				mask[x] = true
			}
			hit = true
		}
		i = j
	}

	if !hit {
		return text, false
	}
	for i := range src {
		if mask[i] {
			src[i] = '*'
		}
	}
	return string(src), true
}
