// Package names holds the lists clients pick a random display name from.
// Edit names.json (or point NAMES_FILE at your own copy) to change them.
// Names are chosen and kept on the device; the server only hands out the lists.
package names

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strings"
)

//go:embed names.json
var builtin []byte

// Lists maps a gender ("nam", "nu") to display names.
type Lists struct {
	Nam []string `json:"nam"`
	Nu  []string `json:"nu"`
}

// Load reads path, or the built-in list when path is empty.
func Load(path string) (*Lists, error) {
	data := builtin
	if path != "" {
		b, err := os.ReadFile(path)
		if err != nil {
			return nil, err
		}
		data = b
	}
	var l Lists
	if err := json.Unmarshal(data, &l); err != nil {
		return nil, fmt.Errorf("names: %w", err)
	}
	l.Nam, l.Nu = clean(l.Nam), clean(l.Nu)
	if len(l.Nam) == 0 || len(l.Nu) == 0 {
		return nil, fmt.Errorf("names: both \"nam\" and \"nu\" need at least one name")
	}
	return &l, nil
}

func clean(in []string) []string {
	out := in[:0]
	for _, s := range in {
		if s = strings.TrimSpace(s); s != "" {
			out = append(out, s)
		}
	}
	return out
}

// Handler serves the lists as JSON (GET /api/names).
func (l *Lists) Handler() http.HandlerFunc {
	body, _ := json.Marshal(l)
	return func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "public, max-age=300")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		_, _ = w.Write(body)
	}
}
