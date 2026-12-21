// Package presets holds the canned messages people can tap in a chat:
// conversation starters ("goi_chuyen") and quick replies ("tra_loi_nhanh").
// Edit presets.json (or point PRESETS_FILE at your own copy) to change them.
package presets

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strings"
	"unicode/utf8"
)

//go:embed presets.json
var builtin []byte

// MaxRunes is the longest preset kept; a chat message can't be longer anyway.
const MaxRunes = 200

type Presets struct {
	GoiChuyen   []string `json:"goi_chuyen"`
	TraLoiNhanh []string `json:"tra_loi_nhanh"`
}

// Load reads path, or the built-in presets when path is empty.
func Load(path string) (*Presets, error) {
	data := builtin
	if path != "" {
		b, err := os.ReadFile(path)
		if err != nil {
			return nil, err
		}
		data = b
	}
	var p Presets
	if err := json.Unmarshal(data, &p); err != nil {
		return nil, fmt.Errorf("presets: %w", err)
	}
	p.GoiChuyen, p.TraLoiNhanh = clean(p.GoiChuyen), clean(p.TraLoiNhanh)
	if len(p.GoiChuyen) == 0 && len(p.TraLoiNhanh) == 0 {
		return nil, fmt.Errorf("presets: \"goi_chuyen\" and \"tra_loi_nhanh\" are both empty")
	}
	return &p, nil
}

func clean(in []string) []string {
	out := []string{}
	seen := map[string]bool{}
	for _, s := range in {
		s = strings.TrimSpace(s)
		if s == "" || seen[s] || utf8.RuneCountInString(s) > MaxRunes {
			continue
		}
		seen[s] = true
		out = append(out, s)
	}
	return out
}

// Handler serves the presets as JSON (GET /api/presets).
func (p *Presets) Handler() http.HandlerFunc {
	body, _ := json.Marshal(p)
	return func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "public, max-age=300")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		_, _ = w.Write(body)
	}
}
