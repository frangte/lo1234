package hub

import (
	"encoding/json"
	"log"
	"net"
	"net/http"
	"regexp"
	"strings"
	"sync"
	"time"

	"github.com/gorilla/websocket"
	"github.com/nakhoa/alo1234/backend/internal/game"
	"github.com/nakhoa/alo1234/backend/internal/geo"
	"github.com/nakhoa/alo1234/backend/internal/region"
)

const (
	writeWait  = 10 * time.Second
	pongWait   = 60 * time.Second
	pingPeriod = 50 * time.Second
	maxMsgSize = 8 * 1024
)

type Client struct {
	hub     *Hub
	conn    *websocket.Conn
	send    chan []byte
	cid     string
	ip      string
	country string

	guess string // province code guessed from the CDN's geolocation header

	// guarded by hub.mu
	room       *Room
	searching  bool
	since      time.Time // when the current search started
	region     string    // province code the user picked ("" = not set)
	same       bool      // prefer strangers from the same province
	hide       bool      // don't show my province to strangers
	name       string    // display name picked on the device, sent with "find"
	gender     string    // "nam" | "nu" | ""
	avatar     string    // mascot mood picked on the device
	pairs      map[string]bool
	lastRoom   *Room  // the chat that ended most recently
	calling    string // pair id of the friend c invited to chat again
	callAt     time.Time
	solo       game.Game // a game against the muffin while waiting
	inviteCode string    // private room code this person is waiting in
	inviteAt   time.Time

	sendMu sync.Mutex
	closed bool
	tokens float64
	last   time.Time
}

// allow is a small token bucket: 3 messages per second, bursts of 8.
func (c *Client) allow() bool {
	now := time.Now()
	c.tokens += now.Sub(c.last).Seconds() * 3
	if c.tokens > 8 {
		c.tokens = 8
	}
	c.last = now
	if c.tokens < 1 {
		return false
	}
	c.tokens--
	return true
}

func (c *Client) sendJSON(v any) {
	b, err := json.Marshal(v)
	if err != nil {
		return
	}
	c.sendMu.Lock()
	defer c.sendMu.Unlock()
	if c.closed {
		return
	}
	select {
	case c.send <- b:
	default:
		// Client is too slow; drop the connection instead of blocking the hub.
		c.closed = true
		close(c.send)
	}
}

func (c *Client) close() {
	c.sendMu.Lock()
	defer c.sendMu.Unlock()
	if !c.closed {
		c.closed = true
		close(c.send)
	}
}

var cidRe = regexp.MustCompile(`^[a-zA-Z0-9-]{16,64}$`)

type Options struct {
	AllowedOrigins []string // empty = allow all (dev)
	TrustProxy     bool     // read client IP from X-Forwarded-For / X-Real-IP
	Geo            *geo.DB  // optional IP→city database for guessing the province
}

// Handler returns the WebSocket endpoint. Clients connect to /ws?cid=<device id>.
func (h *Hub) Handler(opt Options) http.HandlerFunc {
	up := websocket.Upgrader{
		ReadBufferSize:  2048,
		WriteBufferSize: 2048,
		CheckOrigin: func(r *http.Request) bool {
			if len(opt.AllowedOrigins) == 0 {
				return true
			}
			o := r.Header.Get("Origin")
			if o == "" {
				return true // native apps (Flutter) send no Origin; browsers always do
			}
			for _, a := range opt.AllowedOrigins {
				if o == a {
					return true
				}
			}
			return false
		},
	}
	return func(w http.ResponseWriter, r *http.Request) {
		cid := r.URL.Query().Get("cid")
		if !cidRe.MatchString(cid) {
			http.Error(w, "bad cid", http.StatusBadRequest)
			return
		}
		conn, err := up.Upgrade(w, r, nil)
		if err != nil {
			return
		}
		ip := clientIP(r, opt.TrustProxy)
		place := opt.Geo.Lookup(ip)
		c := &Client{
			hub: h, conn: conn, send: make(chan []byte, 64), cid: cid,
			ip: ip, country: country(r, place), guess: guessRegion(r, place),
			pairs: map[string]bool{}, tokens: 8, last: time.Now(),
		}
		h.register(c)
		go c.writePump()
		c.readPump()
	}
}

func (c *Client) readPump() {
	defer func() {
		c.hub.unregister(c)
		c.close()
		c.conn.Close()
	}()
	c.conn.SetReadLimit(maxMsgSize)
	_ = c.conn.SetReadDeadline(time.Now().Add(pongWait))
	c.conn.SetPongHandler(func(string) error { return c.conn.SetReadDeadline(time.Now().Add(pongWait)) })
	for {
		_, data, err := c.conn.ReadMessage()
		if err != nil {
			if websocket.IsUnexpectedCloseError(err, websocket.CloseGoingAway, websocket.CloseNormalClosure, websocket.CloseNoStatusReceived) {
				log.Printf("ws read: %v", err)
			}
			return
		}
		_ = c.conn.SetReadDeadline(time.Now().Add(pongWait))
		var in In
		if json.Unmarshal(data, &in) != nil {
			continue
		}
		c.hub.handle(c, &in)
	}
}

func (c *Client) writePump() {
	t := time.NewTicker(pingPeriod)
	defer func() {
		t.Stop()
		c.conn.Close()
	}()
	for {
		select {
		case b, ok := <-c.send:
			_ = c.conn.SetWriteDeadline(time.Now().Add(writeWait))
			if !ok {
				_ = c.conn.WriteMessage(websocket.CloseMessage, []byte{})
				return
			}
			if err := c.conn.WriteMessage(websocket.TextMessage, b); err != nil {
				return
			}
		case <-t.C:
			_ = c.conn.SetWriteDeadline(time.Now().Add(writeWait))
			if err := c.conn.WriteMessage(websocket.PingMessage, nil); err != nil {
				return
			}
		}
	}
}

func clientIP(r *http.Request, trustProxy bool) string {
	if trustProxy {
		if cf := r.Header.Get("CF-Connecting-IP"); cf != "" {
			return strings.TrimSpace(cf)
		}
		if xf := r.Header.Get("X-Forwarded-For"); xf != "" {
			return strings.TrimSpace(strings.Split(xf, ",")[0])
		}
		if xr := r.Header.Get("X-Real-IP"); xr != "" {
			return xr
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		return r.RemoteAddr
	}
	return host
}

// guessRegion maps the visitor's location to one of the 34 provinces: first
// Cloudflare's visitor location headers (Managed Transform "Add visitor
// location headers"), then the IP database.
func guessRegion(r *http.Request, p geo.Place) string {
	if strings.EqualFold(r.Header.Get("CF-IPCountry"), "VN") {
		if g := region.Guess(r.Header.Get("CF-Region")); g != "" {
			return g
		}
		if g := region.Guess(r.Header.Get("CF-IPCity")); g != "" {
			return g
		}
	}
	if p.Country != "VN" {
		return ""
	}
	if g := region.Guess(p.Subdivision); g != "" {
		return g
	}
	return region.Guess(p.City)
}

// country is the visitor's country code from Cloudflare, else from the IP database.
func country(r *http.Request, p geo.Place) string {
	cc := strings.ToUpper(r.Header.Get("CF-IPCountry"))
	if len(cc) == 2 && cc != "XX" && cc != "T1" {
		return cc
	}
	return p.Country
}
