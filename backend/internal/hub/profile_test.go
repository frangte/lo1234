package hub

import (
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/nakhoa/alo1234/backend/internal/geo"
)

func TestProfileShownToPeer(t *testing.T) {
	url, _ := setup(t)
	a := dial(t, url, "pppppppppppppppppppp")
	b := dial(t, url, "qqqqqqqqqqqqqqqqqqqq")
	a.send(map[string]any{"t": "find", "name": "  anh Minh Dưa Lưới\u202e ", "gender": "nam", "region": "hcm", "avatar": "yeu"})
	a.expect("searching")
	b.send(map[string]any{"t": "find", "name": strings.Repeat("x", 99), "gender": "robot", "avatar": "../../etc"})
	mb := b.expect("matched")
	if mb["name"] != "anh Minh Dưa Lưới" || mb["gender"] != "nam" || mb["region"] != "hcm" || mb["avatar"] != "yeu" {
		t.Fatalf("b sees %v", mb)
	}
	ma := a.expect("matched")
	if ma["name"] != strings.Repeat("x", maxNameRunes) || ma["gender"] != "" || ma["avatar"] != "" {
		t.Fatalf("a sees %v", ma)
	}
}

func TestGuessRegion(t *testing.T) {
	r := httptest.NewRequest("GET", "/ws", nil)
	if g := guessRegion(r, geo.Place{Country: "VN", Subdivision: "Ho Chi Minh"}); g != "hcm" {
		t.Fatalf("hcm: %q", g)
	}
	if g := guessRegion(r, geo.Place{Country: "VN", Subdivision: "Hanoi"}); g != "hanoi" {
		t.Fatalf("hanoi: %q", g)
	}
	if g := guessRegion(r, geo.Place{Country: "VN", Subdivision: "Binh Duong"}); g != "hcm" {
		t.Fatalf("old province alias: %q", g)
	}
	if g := guessRegion(r, geo.Place{Country: "US", Subdivision: "Hanoi"}); g != "" {
		t.Fatalf("outside VN: %q", g)
	}
	r.Header.Set("CF-IPCountry", "VN")
	r.Header.Set("CF-Region", "Da Nang")
	if g := guessRegion(r, geo.Place{Country: "VN", Subdivision: "Hanoi"}); g != "danang" {
		t.Fatalf("cloudflare wins: %q", g)
	}
	if c := country(httptest.NewRequest("GET", "/", nil), geo.Place{Country: "VN"}); c != "VN" {
		t.Fatalf("country from db: %q", c)
	}
}
