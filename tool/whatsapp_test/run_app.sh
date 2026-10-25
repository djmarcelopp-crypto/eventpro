#!/usr/bin/env bash
# D1.4 — sobe tudo e abre o OPPER PRO já apontando para o bridge de teste.
#
#   ./tool/whatsapp_test/run_app.sh              # macOS desktop
#   ./tool/whatsapp_test/run_app.sh -d chrome    # outra plataforma
#
# Usa APENAS os dart-defines do WhatsApp: o build estável e os backups não são
# tocados, e o app de produção continua apontando para o bridge do Supabase.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
ENV_FILE="$HERE/.env.local"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Falta $ENV_FILE"
  echo "  cp tool/whatsapp_test/.env.example tool/whatsapp_test/.env.local"
  exit 1
fi

read_env() { grep -E "^$1=" "$ENV_FILE" | head -1 | cut -d= -f2- | tr -d '[:space:]'; }

PORT="$(read_env TEST_BRIDGE_PORT)"; PORT="${PORT:-8787}"
BRIDGE_KEY="$(read_env BRIDGE_API_KEY)"

if [[ -z "$BRIDGE_KEY" ]]; then
  echo "BRIDGE_API_KEY ausente — rode primeiro: ./tool/whatsapp_test/start.sh --no-tunnel"
  exit 1
fi

node "$HERE/doctor.mjs"

mkdir -p "$HERE/data"
node "$HERE/server.mjs" >"$HERE/data/bridge.log" 2>&1 &
BRIDGE_PID=$!
TUNNEL_PID=""

cleanup() {
  [[ -n "$TUNNEL_PID" ]] && kill "$TUNNEL_PID" 2>/dev/null || true
  kill "$BRIDGE_PID" 2>/dev/null || true
  wait 2>/dev/null || true
}
trap cleanup EXIT INT TERM

for _ in $(seq 1 60); do
  curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 && break
  sleep 0.25
done
curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 || {
  echo "bridge não subiu — veja $HERE/data/bridge.log"
  exit 1
}
echo "bridge local ok em http://127.0.0.1:$PORT"

if command -v cloudflared >/dev/null 2>&1; then
  cloudflared tunnel --url "http://127.0.0.1:$PORT" --no-autoupdate \
    >"$HERE/data/tunnel.log" 2>&1 &
  TUNNEL_PID=$!
  PUBLIC_URL=""
  for _ in $(seq 1 120); do
    PUBLIC_URL="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$HERE/data/tunnel.log" | grep -vE '^https://(api|www)\.' | head -1 || true)"
    [[ -n "$PUBLIC_URL" ]] && break
    sleep 0.5
  done
  if [[ -n "$PUBLIC_URL" ]]; then
    echo ""
    echo "Webhook para o App Dashboard:"
    echo "  URL : $PUBLIC_URL/"
    echo "  Token de verificação : $(read_env WHATSAPP_VERIFY_TOKEN)"
    echo ""
  else
    echo "túnel não subiu (siga sem ele; o app funciona, a Meta não alcança)"
  fi
fi

cd "$ROOT"
exec flutter run -d macos "$@" \
  --dart-define=WHATSAPP_BRIDGE_ENDPOINT="http://127.0.0.1:$PORT" \
  --dart-define=WHATSAPP_BRIDGE_KEY="$BRIDGE_KEY"
