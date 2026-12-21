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
	"time"

	"github.com/nakhoa/alo1234/backend/internal/filter"
	"github.com/nakhoa/alo1234/backend/internal/game"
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
	badWords, err := filter.Load(os.Getenv("BADWORDS_FILE"))
	if err != nil {
		log.Fatalf("badwords: %v", err)
	}
	h.Filter = badWords
	game.Clean = func(s string) string { out, _ := badWords.Clean(s); return out }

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
			// The moderator page (/admin on the web app) may live on another origin.
			if o := r.Header.Get("Origin"); o != "" && originOK(o, origins) {
				w.Header().Set("Access-Control-Allow-Origin", o)
				w.Header().Set("Access-Control-Allow-Headers", "Authorization, Content-Type")
				w.Header().Set("Access-Control-Allow-Methods", "GET, POST")
				w.Header().Set("Vary", "Origin")
			}
			if r.Method == http.MethodOptions {
				w.WriteHeader(http.StatusNoContent)
				return
			}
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
		// Newest first, each with how it was handled and how many times that person was reported.
		reps := st.Reports(limit(r))
		done := st.Resolutions()
		count := map[string]int{}
		for _, rp := range reps {
			count[rp.ReportedCID]++
		}
		out := make([]map[string]any, 0, len(reps))
		for i := len(reps) - 1; i >= 0; i-- {
			rp := reps[i]
			m := map[string]any{"report": rp, "times": count[rp.ReportedCID], "banned": st.Banned(rp.ReportedCID, rp.ReportedIP)}
			if d, ok := done[rp.ID]; ok {
				m["done"] = d
			}
			out = append(out, m)
		}
		writeJSON(w, out)
	}))
	// POST {"report":"id","action":"ignore"|"ban","days":7} – days 0 = forever.
	mux.HandleFunc("/api/admin/resolve", admin(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			http.Error(w, "POST only", http.StatusMethodNotAllowed)
			return
		}
		var in struct {
			Report string `json:"report"`
			Action string `json:"action"`
			Days   int    `json:"days"`
		}
		if err := json.NewDecoder(r.Body).Decode(&in); err != nil || in.Report == "" || (in.Action != "ignore" && in.Action != "ban") {
			http.Error(w, "bad request", http.StatusBadRequest)
			return
		}
		var rep *store.Report
		for _, rp := range st.Reports(1000) {
			if rp.ID == in.Report {
				rp := rp
				rep = &rp
			}
		}
		if rep == nil {
			http.Error(w, "no such report", http.StatusNotFound)
			return
		}
		kicked := 0
		if in.Action == "ban" {
			until := time.Now().AddDate(100, 0, 0)
			if in.Days > 0 {
				until = time.Now().Add(time.Duration(in.Days) * 24 * time.Hour)
			}
			// Device id only: in Vietnam many phones share one carrier IP, so an IP ban would hit strangers.
			st.BanKey("cid:"+rep.ReportedCID, until, "report "+rep.ID)
			kicked = h.Kick(rep.ReportedCID, "")
		}
		st.Resolve(in.Report, in.Action)
		writeJSON(w, map[string]any{"ok": true, "kicked": kicked})
	}))
	mux.HandleFunc("/api/admin/bans", admin(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, st.Bans())
	}))
	// POST {"key":"cid:x"|"ip:y"}
	mux.HandleFunc("/api/admin/unban", admin(func(w http.ResponseWriter, r *http.Request) {
		var in struct {
			Key string `json:"key"`
		}
		if r.Method != http.MethodPost || json.NewDecoder(r.Body).Decode(&in) != nil || in.Key == "" {
			http.Error(w, "bad request", http.StatusBadRequest)
			return
		}
		st.Unban(in.Key)
		writeJSON(w, map[string]any{"ok": true})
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

// originOK: with no ALLOWED_ORIGINS set (local dev) any origin may call; otherwise only the listed ones.
func originOK(o string, allowed []string) bool {
	if len(allowed) == 0 {
		return true
	}
	for _, a := range allowed {
		if a == o {
			return true
		}
	}
	return false
}
