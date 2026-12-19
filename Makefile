# alo1234 – tiện lệnh dev
.PHONY: dev-backend dev-web test build run

dev-backend:      ## chạy Go backend ở :8080
	cd backend && go run ./cmd/server

dev-web:          ## chạy React (Vite) ở :5173, tự proxy /ws sang :8080
	cd web && npm install && npm run dev

test:
	cd backend && go test -race ./...
	cd web && npm run build

build:            ## build 1 binary + web tĩnh
	cd web && npm ci && npm run build
	cd backend && go build -o bin/alo1234 ./cmd/server

run: build        ## chạy bản production local: http://localhost:8080
	cd backend && STATIC_DIR=../web/dist ./bin/alo1234
