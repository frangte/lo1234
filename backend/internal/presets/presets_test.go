package presets

import (
	"os"
	"path/filepath"
	"testing"
)

func TestBuiltin(t *testing.T) {
	p, err := Load("")
	if err != nil {
		t.Fatal(err)
	}
	if len(p.GoiChuyen) == 0 || len(p.TraLoiNhanh) == 0 {
		t.Fatalf("empty built-in presets: %+v", p)
	}
}

func TestFileIsCleaned(t *testing.T) {
	f := filepath.Join(t.TempDir(), "p.json")
	os.WriteFile(f, []byte(`{"goi_chuyen":["  a ","","a","b"]}`), 0o644)
	p, err := Load(f)
	if err != nil {
		t.Fatal(err)
	}
	if len(p.GoiChuyen) != 2 || p.GoiChuyen[0] != "a" || len(p.TraLoiNhanh) != 0 {
		t.Fatalf("got %+v", p)
	}
	os.WriteFile(f, []byte(`{}`), 0o644)
	if _, err := Load(f); err == nil {
		t.Fatal("empty file should fail")
	}
}
