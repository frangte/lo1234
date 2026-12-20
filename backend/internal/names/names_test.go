package names

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoad(t *testing.T) {
	l, err := Load("")
	if err != nil || len(l.Nam) == 0 || len(l.Nu) == 0 {
		t.Fatalf("builtin: %v %+v", err, l)
	}
	p := filepath.Join(t.TempDir(), "n.json")
	_ = os.WriteFile(p, []byte(`{"nam":[" A ",""],"nu":["B"]}`), 0o644)
	l, err = Load(p)
	if err != nil || len(l.Nam) != 1 || l.Nam[0] != "A" {
		t.Fatalf("file: %v %+v", err, l)
	}
	_ = os.WriteFile(p, []byte(`{"nam":["A"]}`), 0o644)
	if _, err := Load(p); err == nil {
		t.Fatal("empty nu should fail")
	}
}
