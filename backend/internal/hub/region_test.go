package hub

import (
	"testing"
	"time"
)

func TestSameRegionMatching(t *testing.T) {
	RegionWait = 300 * time.Millisecond
	defer func() { RegionWait = 10 * time.Second }()
	url, _ := setup(t)

	hn := dial(t, url, "hnhnhnhnhnhnhnhnhnhn")
	sg := dial(t, url, "sgsgsgsgsgsgsgsgsgsg")
	sg2 := dial(t, url, "sg2sg2sg2sg2sg2sg2sg2")

	hn.send(map[string]any{"t": "find", "region": "hanoi", "same": true})
	hn.expect("searching")
	sg.send(map[string]any{"t": "find", "region": "hcm", "same": true})
	sg.expect("searching") // different province, both want their own: no match yet

	sg2.send(map[string]any{"t": "find", "region": "hcm", "same": true, "hide": true})
	if m := sg2.expect("matched"); m["region"] != "hcm" {
		t.Fatalf("sg2 should see hcm, got %v", m)
	}
	if m := sg.expect("matched"); m["region"] != "" {
		t.Fatalf("sg2 hid its province, got %v", m)
	}

	// hn is alone; after RegionWait anyone may match. A newcomer from Huế gets paired by the rematch loop.
	hue := dial(t, url, "huehuehuehuehuehuehue")
	hue.send(map[string]any{"t": "find", "region": "hue"})
	time.Sleep(50 * time.Millisecond)
	if m := hn.expect("matched"); m["region"] != "hue" {
		t.Fatalf("hn fallback match: %v", m)
	}
	hue.expect("matched")
}

func TestInvalidRegionIgnored(t *testing.T) {
	url, _ := setup(t)
	a := dial(t, url, "aaaaaaaaaaaaaaaaaaaa")
	b := dial(t, url, "bbbbbbbbbbbbbbbbbbbb")
	a.send(map[string]any{"t": "find", "region": "<script>", "same": true})
	a.expect("searching")
	b.send(map[string]any{"t": "find"})
	if m := b.expect("matched"); m["region"] != "" {
		t.Fatalf("got %v", m)
	}
}
