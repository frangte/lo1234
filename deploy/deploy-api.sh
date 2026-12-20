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
#   API_PORT         default 18234 (local port the Go server listens on; Caddy proxies to it)
#   GOARCH           default: detected from the server (amd64 / arm64)
#   SSH_OPTS         extra ssh options, e.g. "-i ~/.ssh/lo1234 -p 2222"
set -euo pipefail

API_DOMAIN="${API_DOMAIN:-api.lo1234.tinymap.live}"
WEB_ORIGIN="${WEB_ORIGIN:-https://lo1234.tinymap.live}"
BEHIND_CLOUDFLARE="${BEHIND_CLOUDFLARE:-0}"
GOARCH="${GOARCH:-}"
API_PORT="${API_PORT:-18234}"
SSH_OPTS="${SSH_OPTS:-}"
CMD="${1:-deploy}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/deploy/build"
BIN="lo1234-api"
REMOTE_DIR=/opt/lo1234

die() { echo "✗ $*" >&2; exit 1; }
step() { echo "→ $*"; }

[ -n "${DEPLOY_HOST:-}" ] || [ "$CMD" = build ] || die "set DEPLOY_HOST, e.g. DEPLOY_HOST=root@1.2.3.4 $0 $CMD"
# shellcheck disable=SC2086,SC2029
remote() { ssh $SSH_OPTS "$DEPLOY_HOST" "$@"; }
# shellcheck disable=SC2086
upload() { scp $SSH_OPTS "$1" "$DEPLOY_HOST:$2"; }

detect_arch() {
  [ -n "$GOARCH" ] && return
  case "$(remote uname -m)" in
    x86_64|amd64) GOARCH=amd64 ;;
    aarch64|arm64) GOARCH=arm64 ;;
    *) die "unsupported server CPU: $(remote uname -m)" ;;
  esac
}

# Builds deploy/build/lo1234-api-linux-$GOARCH. Without Go installed, uses the prebuilt binary if present.
build() {
  GOARCH="${GOARCH:-amd64}"
  OUT="$BUILD/$BIN-linux-$GOARCH"
  if ! command -v go >/dev/null; then
    [ -x "$OUT" ] || die "Go is not installed and no prebuilt $OUT (brew install go)"
    step "Go not installed, using prebuilt $OUT"
    return
  fi
  step "test backend"
  (cd "$ROOT/backend" && go test ./...)
  step "build linux/$GOARCH binary"
  mkdir -p "$BUILD"
  (cd "$ROOT/backend" && CGO_ENABLED=0 GOOS=linux GOARCH="$GOARCH" \
    go build -trimpath -ldflags "-s -w -X main.version=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo dev)" \
    -o "$OUT" ./cmd/server)
}

need_root() {
  # shellcheck disable=SC2016 # expands on the server
  remote '[ "$(id -u)" = 0 ] || sudo -n true' 2>/dev/null ||
    die "$DEPLOY_HOST needs root, or sudo without a password prompt (or use DEPLOY_HOST=root@...)"
}

setup() {
  need_root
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
  remote "API_DOMAIN='$API_DOMAIN' WEB_ORIGIN='$WEB_ORIGIN' API_PORT='$API_PORT' STRIP='$STRIP' bash -s" <<'REMOTE'
set -euo pipefail
SUDO=""; [ "$(id -u)" = 0 ] || SUDO="sudo"

# The port must be free, or already ours.
if command -v ss >/dev/null; then
  USED="$($SUDO ss -Hltnp "sport = :$API_PORT" 2>/dev/null || true)"
elif (exec 3<>"/dev/tcp/127.0.0.1/$API_PORT") 2>/dev/null && ! systemctl is-active --quiet lo1234-api 2>/dev/null; then
  USED="something is listening on 127.0.0.1:$API_PORT"
else
  USED=""
fi
if [ -n "$USED" ] && ! echo "$USED" | grep -q lo1234-api; then
  echo "  port $API_PORT is already used by:" >&2; echo "$USED" >&2
  echo "  pick another one: API_PORT=<port> ./deploy/deploy-api.sh setup" >&2
  exit 1
fi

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
ADDR=127.0.0.1:$API_PORT
DATA_DIR=/var/lib/lo1234
ALLOWED_ORIGINS=$WEB_ORIGIN
TRUST_PROXY=1
ADMIN_TOKEN=$TOKEN
EOF
  $SUDO chmod 600 /etc/lo1234/api.env
  echo "  ADMIN_TOKEN created in /etc/lo1234/api.env"
else
  # keep the existing token, update the origin
  $SUDO sed -i -e "s#^ALLOWED_ORIGINS=.*#ALLOWED_ORIGINS=$WEB_ORIGIN#" -e "s#^ADDR=.*#ADDR=127.0.0.1:$API_PORT#" /etc/lo1234/api.env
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
	reverse_proxy 127.0.0.1:$API_PORT
}
EOF
CF=/etc/caddy/Caddyfile
SITE=/etc/caddy/sites/lo1234-api.caddy
# Undo the line an earlier version of this script appended (it duplicated sites already imported).
if ! $SUDO caddy validate --config "$CF" >/dev/null 2>&1 && [ "$($SUDO tail -n 1 "$CF")" = 'import sites/*' ]; then
  $SUDO sed -i '$d' "$CF"
  echo "  removed the duplicate 'import sites/*' line added by the previous run"
fi
$SUDO caddy validate --config "$CF" >/dev/null 2>&1 || { echo "  $CF is invalid before our change, not touching it" >&2; $SUDO caddy validate --config "$CF" >&2; exit 1; }

# Only add an import if the existing config does not already load our site file.
if $SUDO caddy adapt --config "$CF" 2>/dev/null | grep -q "\"$API_DOMAIN\""; then
  echo "  $API_DOMAIN already loaded by the existing Caddyfile"
else
  $SUDO cp "$CF" "$CF.bak-lo1234"
  echo "import $SITE" | $SUDO tee -a "$CF" >/dev/null
  if ! $SUDO caddy validate --config "$CF" >/dev/null 2>&1; then
    $SUDO cp "$CF.bak-lo1234" "$CF"
    echo "  adding the import broke the Caddyfile; restored the original" >&2
    exit 1
  fi
  echo "  added 'import $SITE' to $CF (backup: $CF.bak-lo1234)"
fi

$SUDO systemctl daemon-reload
$SUDO systemctl enable lo1234-api >/dev/null
$SUDO systemctl reload caddy || $SUDO systemctl restart caddy
echo "  setup done"
REMOTE
  echo "✓ server ready. Point DNS A record $API_DOMAIN → server IP, then run: $0"
}

deploy() {
  need_root
  detect_arch
  build
  step "upload"
  upload "$BUILD/$BIN-linux-$GOARCH" "/tmp/$BIN.new"
  step "install + restart"
  remote "bash -s" <<REMOTE
set -euo pipefail
SUDO=""; [ "\$(id -u)" = 0 ] || SUDO="sudo"
[ -f /etc/systemd/system/lo1234-api.service ] || { echo "run '$0 setup' first" >&2; exit 1; }
\$SUDO install -m 755 /tmp/$BIN.new $REMOTE_DIR/$BIN.new && rm -f /tmp/$BIN.new
[ -f $REMOTE_DIR/$BIN ] && \$SUDO cp $REMOTE_DIR/$BIN $REMOTE_DIR/$BIN.prev
\$SUDO mv $REMOTE_DIR/$BIN.new $REMOTE_DIR/$BIN
# IP -> province database (DB-IP "IP to City Lite", CC BY 4.0), refreshed monthly.
GEO=$REMOTE_DIR/dbip-city-lite.mmdb
if [ ! -s "\$GEO" ] || [ -n "\$(find "\$GEO" -mtime +32 2>/dev/null)" ]; then
  for m in "\$(date +%Y-%m)" "\$(date -d '-1 month' +%Y-%m)"; do
    if curl -fsSL --max-time 300 "https://download.db-ip.com/free/dbip-city-lite-\$m.mmdb.gz" -o /tmp/dbip.mmdb.gz; then
      gunzip -f /tmp/dbip.mmdb.gz && \$SUDO install -m 644 /tmp/dbip.mmdb "\$GEO" && rm -f /tmp/dbip.mmdb && echo "  geo db \$m" && break
    fi
  done
  [ -s "\$GEO" ] || echo "  ! could not download the geo db; province guessing from IP stays off" >&2
fi
if [ -s "\$GEO" ] && ! \$SUDO grep -q '^GEOIP_DB=' /etc/lo1234/api.env; then
  echo "GEOIP_DB=\$GEO" | \$SUDO tee -a /etc/lo1234/api.env >/dev/null
fi
\$SUDO systemctl restart lo1234-api
ADDR=\$(\$SUDO sed -n 's/^ADDR=//p' /etc/lo1234/api.env)
for i in \$(seq 1 20); do
  if curl -fsS "http://\$ADDR/api/health" >/dev/null 2>&1; then echo "  healthy"; exit 0; fi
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
  build) for a in amd64 arm64; do GOARCH=$a; build; done; echo "✓ $BUILD" ;;
  logs) remote "journalctl -u lo1234-api -f -n 100" ;;
  status) remote "systemctl --no-pager status lo1234-api; curl -s http://127.0.0.1:$API_PORT/api/stats; echo" ;;
  rollback)
    remote "set -e; S=''; [ \"\$(id -u)\" = 0 ] || S=sudo; \$S cp $REMOTE_DIR/$BIN.prev $REMOTE_DIR/$BIN && \$S systemctl restart lo1234-api && echo '✓ rolled back'" ;;
  *) die "unknown command: $CMD (setup|deploy|build|logs|status|rollback)" ;;
esac
