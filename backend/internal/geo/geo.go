// Package geo looks up an IP address in a MaxMind-format city database
// (DB-IP "IP to City Lite" or GeoLite2-City). It is optional: with no
// database every lookup returns an empty Place.
package geo

import (
	"net"

	"github.com/oschwald/maxminddb-golang"
)

// Place is the part of a city record lo1234 uses.
type Place struct {
	Country     string // ISO code, e.g. "VN"
	Subdivision string // first-level region in English, e.g. "Ho Chi Minh"
	City        string
}

type record struct {
	Country struct {
		ISOCode string `maxminddb:"iso_code"`
	} `maxminddb:"country"`
	Subdivisions []struct {
		Names map[string]string `maxminddb:"names"`
	} `maxminddb:"subdivisions"`
	City struct {
		Names map[string]string `maxminddb:"names"`
	} `maxminddb:"city"`
}

// DB is safe for concurrent use. A nil *DB is valid and finds nothing.
type DB struct{ r *maxminddb.Reader }

// Open opens the database at path. An empty path returns (nil, nil).
func Open(path string) (*DB, error) {
	if path == "" {
		return nil, nil
	}
	r, err := maxminddb.Open(path)
	if err != nil {
		return nil, err
	}
	return &DB{r: r}, nil
}

// Lookup returns what the database knows about ip.
func (d *DB) Lookup(ip string) Place {
	if d == nil || d.r == nil {
		return Place{}
	}
	addr := net.ParseIP(ip)
	if addr == nil {
		return Place{}
	}
	var rec record
	if err := d.r.Lookup(addr, &rec); err != nil {
		return Place{}
	}
	p := Place{Country: rec.Country.ISOCode, City: rec.City.Names["en"]}
	if len(rec.Subdivisions) > 0 {
		p.Subdivision = rec.Subdivisions[0].Names["en"]
	}
	return p
}
