module github.com/nakhoa/alo1234/backend

go 1.22

require (
	github.com/gorilla/websocket v1.5.3
	github.com/oschwald/maxminddb-golang v1.13.1
)

require golang.org/x/sys v0.21.0 // indirect

// golang.org/x/sys is the same module mirrored on GitHub; this keeps builds working where golang.org is blocked.
replace golang.org/x/sys => github.com/golang/sys v0.21.0
