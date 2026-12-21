package main

import (
	"crypto/subtle"
	"encoding/json"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"

	"github.com/nakhoa/alo1234/backend/internal/geo"
	"github.com/nakhoa/alo1234/backend/internal/hub"
	"github.com/nakhoa/alo1234/backend/internal/names"
	"github.com/nakhoa/alo1234/backend/internal/presets"
	"github.com/nakhoa/alo1234/backend/internal/store"
)

// version is set at build time: -ldflags "-X main.version=<git sha>"
var version = "dev"

func env(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func main() {
	addr := env("ADDR", ":8080")
	dataDir := env("DATA_DIR", "./data")
	staticDir := os.Getenv("STATIC_DIR") // e.g. ../web/dist to serve the built frontend
	adminToken := os.Getenv("ADMIN_TOKEN")

	st, err := store.Open(dataDir)
	if err != nil {
		log.Fatalf("store: %v", err)
	}
	h := hub.New(st)

	// Optional IP→city database (DB-IP "IP to City Lite", MMDB format) for guessing the province.
	geoDB, err := geo.Open(os.Getenv("GEOIP_DB"))
	if err != nil {
		log.Printf("geo: %v (province guessing from IP is off)", err)
	}
	nameLists, err := names.Load(os.Getenv("NAMES_FILE"))
	if err != nil {
		log.Fatalf("names: %v", err)
	}
	chatPresets, err := presets.Load(os.Getenv("PRESETS_FILE"))
	if err != nil {
		log.Fatalf("presets: %v", err)
	}

	var origins []string
	if o := os.Getenv("ALLOWED_ORIGINS"); o != "" {
		for _, s := range strings.Split(o, ",") {
			origins = append(origins, strings.TrimSpace(s))
		}
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/ws", h.Handler(hub.Options{AllowedOrigins: origins, TrustProxy: os.Getenv("TRUST_PROXY") == "1", Geo: geoDB}))
	mux.HandleFunc("/api/names", nameLists.Handler())
	mux.HandleFunc("/api/presets", chatPresets.Handler())
	mux.HandleFunc("/api/health", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, map[string]string{"status": "ok", "version": version})
	})
	mux.HandleFunc("/api/stats", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, h.Stats())
	})

	// Moderator endpoints. Disabled unless ADMIN_TOKEN is set.
	admin := func(fn http.HandlerFunc) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			tok := strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer ")
			if adminToken == "" || subtle.ConstantTimeCompare([]byte(tok), []byte(adminToken)) != 1 {
				http.Error(w, "unauthorized", http.StatusUnauthorized)
				return
			}
			fn(w, r)
		}
	}
	limit := func(r *http.Request) int {
		n, _ := strconv.Atoi(r.URL.Query().Get("limit"))
		if n <= 0 || n > 1000 {
			n = 100
		}
		return n
	}
	mux.HandleFunc("/api/admin/reports", admin(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, st.Reports(limit(r)))
	}))
	mux.HandleFunc("/api/admin/sessions", admin(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, st.Sessions(limit(r)))
	}))

	if staticDir != "" {
		mux.Handle("/", spa(staticDir))
	}

	log.Printf("lo1234 backend %s listening on %s (data: %s)", version, addr, dataDir)
	log.Fatal(http.ListenAndServe(addr, mux))
}

func writeJSON(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(v)
}

// spa serves the built React app and falls back to index.html for client routes.
func spa(dir string) http.Handler {
	fs := http.FileServer(http.Dir(dir))
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		p := filepath.Join(dir, filepath.Clean("/"+r.URL.Path))
		if fi, err := os.Stat(p); err != nil || fi.IsDir() {
			http.ServeFile(w, r, filepath.Join(dir, "index.html"))
			return
		}
		if strings.HasPrefix(r.URL.Path, "/lottie/") {
			w.Header().Set("Cache-Control", "public, max-age=86400") // same as render.yaml
		}
		fs.ServeHTTP(w, r)
	})
}
