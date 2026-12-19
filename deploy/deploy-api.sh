#!/usr/bin/env bash
# Deploy the lo1234 Go backend to a Linux server (Ubuntu/Debian) behind Caddy (auto HTTPS).
#
#   DEPLOY_HOST=root@1.2.3.4 ./deploy/deploy-api.sh setup    # first time: Caddy, user, systemd, config
#   DEPLOY_HOST=root@1.2.3.4 ./deploy/deploy-api.sh          # build, test, upload, restart, health check
#   DEPLOY_HOST=root@1.2.3.4 ./deploy/deploy-api.sh logs     # follow logs
#   DEPLOY_HOST=root@1.2.3.4 ./deploy/deploy-api.sh status
#   DEPLOY_HOST=root@1.2.3.4 ./deploy/deploy-api.sh rollback # back to the previous binary
#
# Optional env:
#   API_DOMAIN       default api.lo1234.tinymap.live
#   WEB_ORIGIN       default https://lo1234.tinymap.live (only origin browsers may connect from)
#   BEHIND_CLOUDFLARE=1  set if DNS for API_DOMAIN is proxied (orange cloud) by Cloudflare
#   GOARCH           default amd64 (use arm64 for ARM servers)
#   SSH_OPTS         extra ssh options, e.g. "-i ~/.ssh/lo1234 -p 2222"
set -euo pipefail

API_DOMAIN="${API_DOMAIN:-api.lo1234.tinymap.live}"
WEB_ORIGIN="${WEB_ORIGIN:-https://lo1234.tinymap.live}"
BEHIND_CLOUDFLARE="${BEHIND_CLOUDFLARE:-0}"
GOARCH="${GOARCH:-amd64}"
SSH_OPTS="${SSH_OPTS:-}"
CMD="${1:-deploy}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/deploy/build"
BIN="lo1234-api"
REMOTE_DIR=/opt/lo1234

die() { echo "✗ $*" >&2; exit 1; }
step() { echo "→ $*"; }

[ -n "${DEPLOY_HOST:-}" ] || die "set DEPLOY_HOST, e.g. DEPLOY_HOST=root@1.2.3.4 $0 $CMD"
# shellcheck disable=SC2086,SC2029
remote() { ssh $SSH_OPTS "$DEPLOY_HOST" "$@"; }
# shellcheck disable=SC2086
upload() { scp $SSH_OPTS "$1" "$DEPLOY_HOST:$2"; }

build() {
  command -v go >/dev/null || die "Go is not installed (brew install go)"
  step "test backend"
  (cd "$ROOT/backend" && go test ./...)
  step "build linux/$GOARCH binary"
  mkdir -p "$BUILD"
  (cd "$ROOT/backend" && CGO_ENABLED=0 GOOS=linux GOARCH="$GOARCH" \
    go build -trimpath -ldflags "-s -w -X main.version=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo dev)" \
    -o "$BUILD/$BIN" ./cmd/server)
}

setup() {
  step "setting up $DEPLOY_HOST for $API_DOMAIN"
  if [ "$BEHIND_CLOUDFLARE" = "1" ]; then
    # Cloudflare sets the real client IP and location headers.
    STRIP=""
  else
    # Not behind Cloudflare: nobody may fake these headers.
    STRIP="request_header -CF-Connecting-IP
	request_header -CF-IPCountry
	request_header -CF-Region
	request_header -CF-IPCity"
  fi
  remote "API_DOMAIN='$API_DOMAIN' WEB_ORIGIN='$WEB_ORIGIN' STRIP='$STRIP' bash -s" <<'REMOTE'
set -euo pipefail
SUDO=""; [ "$(id -u)" = 0 ] || SUDO="sudo"

if ! command -v caddy >/dev/null; then
  echo "  installing Caddy"
  $SUDO apt-get update -y
  $SUDO apt-get install -y debian-keyring debian-archive-keyring apt-transport-https curl gnupg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | $SUDO gpg --batch --yes --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | $SUDO tee /etc/apt/sources.list.d/caddy-stable.list >/dev/null
  $SUDO chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list
  $SUDO apt-get update -y
  $SUDO apt-get install -y caddy
fi

id lo1234 >/dev/null 2>&1 || $SUDO useradd --system --home /var/lib/lo1234 --shell /usr/sbin/nologin lo1234
$SUDO mkdir -p /opt/lo1234 /etc/lo1234 /etc/caddy/sites

if [ ! -f /etc/lo1234/api.env ]; then
  TOKEN="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  $SUDO tee /etc/lo1234/api.env >/dev/null <<EOF
ADDR=127.0.0.1:8080
DATA_DIR=/var/lib/lo1234
ALLOWED_ORIGINS=$WEB_ORIGIN
TRUST_PROXY=1
ADMIN_TOKEN=$TOKEN
EOF
  $SUDO chmod 600 /etc/lo1234/api.env
  echo "  ADMIN_TOKEN created in /etc/lo1234/api.env"
else
  # keep the existing token, update the origin
  $SUDO sed -i "s#^ALLOWED_ORIGINS=.*#ALLOWED_ORIGINS=$WEB_ORIGIN#" /etc/lo1234/api.env
fi

$SUDO tee /etc/systemd/system/lo1234-api.service >/dev/null <<'EOF'
[Unit]
Description=lo1234 API (WebSocket chat backend)
After=network-online.target
Wants=network-online.target

[Service]
User=lo1234
EnvironmentFile=/etc/lo1234/api.env
ExecStart=/opt/lo1234/lo1234-api
Restart=always
RestartSec=2
StateDirectory=lo1234
LimitNOFILE=65536
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF

$SUDO tee /etc/caddy/sites/lo1234-api.caddy >/dev/null <<EOF
$API_DOMAIN {
	$STRIP
	encode gzip
	reverse_proxy 127.0.0.1:8080
}
EOF
grep -q 'import sites/\*' /etc/caddy/Caddyfile 2>/dev/null || echo 'import sites/*' | $SUDO tee -a /etc/caddy/Caddyfile >/dev/null

$SUDO systemctl daemon-reload
$SUDO systemctl enable lo1234-api >/dev/null
$SUDO caddy validate --config /etc/caddy/Caddyfile >/dev/null
$SUDO systemctl reload caddy || $SUDO systemctl restart caddy
echo "  setup done"
REMOTE
  echo "✓ server ready. Point DNS A record $API_DOMAIN → server IP, then run: $0"
}

deploy() {
  build
  step "upload"
  upload "$BUILD/$BIN" "/tmp/$BIN.new"
  step "install + restart"
  remote "bash -s" <<REMOTE
set -euo pipefail
SUDO=""; [ "\$(id -u)" = 0 ] || SUDO="sudo"
[ -f /etc/systemd/system/lo1234-api.service ] || { echo "run '$0 setup' first" >&2; exit 1; }
\$SUDO install -m 755 /tmp/$BIN.new $REMOTE_DIR/$BIN.new && rm -f /tmp/$BIN.new
[ -f $REMOTE_DIR/$BIN ] && \$SUDO cp $REMOTE_DIR/$BIN $REMOTE_DIR/$BIN.prev
\$SUDO mv $REMOTE_DIR/$BIN.new $REMOTE_DIR/$BIN
\$SUDO systemctl restart lo1234-api
for i in \$(seq 1 20); do
  if curl -fsS http://127.0.0.1:8080/api/health >/dev/null 2>&1; then echo "  healthy"; exit 0; fi
  sleep 0.5
done
echo "  not healthy, rolling back" >&2
if [ -f $REMOTE_DIR/$BIN.prev ]; then \$SUDO cp $REMOTE_DIR/$BIN.prev $REMOTE_DIR/$BIN; \$SUDO systemctl restart lo1234-api; fi
\$SUDO journalctl -u lo1234-api -n 30 --no-pager >&2
exit 1
REMOTE
  step "check https://$API_DOMAIN/api/health"
  if curl -fsS --max-time 10 "https://$API_DOMAIN/api/health"; then
    echo; echo "✓ deployed: wss://$API_DOMAIN/ws"
  else
    echo "! service is up on the server, but https://$API_DOMAIN is not reachable yet (DNS or certificate still pending?)"
  fi
}

case "$CMD" in
  setup) setup ;;
  deploy) deploy ;;
  build) build; echo "✓ $BUILD/$BIN" ;;
  logs) remote "journalctl -u lo1234-api -f -n 100" ;;
  status) remote "systemctl --no-pager status lo1234-api; curl -s http://127.0.0.1:8080/api/stats; echo" ;;
  rollback)
    remote "set -e; S=''; [ \"\$(id -u)\" = 0 ] || S=sudo; \$S cp $REMOTE_DIR/$BIN.prev $REMOTE_DIR/$BIN && \$S systemctl restart lo1234-api && echo '✓ rolled back'" ;;
  *) die "unknown command: $CMD (setup|deploy|build|logs|status|rollback)" ;;
esac
