package geo

import "testing"

func TestLookup(t *testing.T) {
	db, err := Open("testdata/GeoLite2-City-Test.mmdb")
	if err != nil {
		t.Fatal(err)
	}
	p := db.Lookup("81.2.69.142")
	if p.Country != "GB" || p.Subdivision != "England" || p.City != "London" {
		t.Fatalf("got %+v", p)
	}
	if (db.Lookup("not an ip") != Place{}) {
		t.Fatal("bad ip should be empty")
	}
	var none *DB
	if (none.Lookup("81.2.69.142") != Place{}) {
		t.Fatal("nil db should be empty")
	}
	if d, err := Open(""); d != nil || err != nil {
		t.Fatal("empty path should be nil, nil")
	}
}
