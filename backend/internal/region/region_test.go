package region

import "testing"

func TestGuess(t *testing.T) {
	cases := map[string]string{
		"Ho Chi Minh":           "hcm",
		"Ho Chi Minh City":      "hcm",
		"Thành phố Hồ Chí Minh": "hcm",
		"Binh Duong Province":   "hcm",
		"Hanoi":                 "hanoi",
		"Da Nang":               "danang",
		"Quang Nam Province":    "danang",
		"Phu Yen":               "daklak",
		"Tỉnh Đắk Lắk":          "daklak",
		"Dak Lak":               "daklak",
		"Ha Tinh Province":      "hatinh",
		"Thua Thien-Hue":        "hue",
		"Haiphong":              "haiphong",
		"Ba Ria-Vung Tau":       "hcm",
		"Kien Giang":            "angiang",
		"California":            "",
		"":                      "",
	}
	for in, want := range cases {
		if got := Guess(in); got != want {
			t.Errorf("Guess(%q) = %q, want %q", in, got, want)
		}
	}
	if len(All) != 34 {
		t.Fatalf("want 34 provinces, got %d", len(All))
	}
}
