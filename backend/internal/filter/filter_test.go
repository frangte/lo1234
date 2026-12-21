package filter

import "testing"

func TestClean(t *testing.T) {
	f, err := Load("")
	if err != nil {
		t.Fatal(err)
	}
	cases := map[string]string{
		"hello bồ":                  "hello bồ",
		"ĐM thằng này":              "** thằng này",
		"vcl luôn!":                 "*** luôn!",
		"địt   mẹ nó":               "***   ** nó",
		"các bạn ơi":                "các bạn ơi", // "các" isn't "cặc"
		"lollipop ngon":             "lollipop ngon",
		"đồ chó, thật sự":           "** ***, thật sự",
		"I love my dog":             "I love my dog",
		"Fuck":                      "****",
		"trong tiếng anh là sexy á": "trong tiếng anh là sexy á",
	}
	for in, want := range cases {
		if got, _ := f.Clean(in); got != want {
			t.Errorf("Clean(%q) = %q, want %q", in, got, want)
		}
	}
	var nilF *Filter
	if got, hit := nilF.Clean("đm"); got != "đm" || hit {
		t.Fatal("nil filter should pass text through")
	}
}
