#!/usr/bin/env bash
# D1.4 — sobe o ambiente de teste do WhatsApp de ponta a ponta.
#
#   ./tool/whatsapp_test/start.sh            # bridge local + túnel público
#   ./tool/whatsapp_test/start.sh --no-tunnel # só o bridge, sem túnel
#
# O que ele NÃO faz: não fala com o Supabase, não altera secrets de produção,
# não toca no número comercial, não envia mensagem para cliente.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$HERE/.env.local"
WITH_TUNNEL=1
[[ "${1:-}" == "--no-tunnel" ]] && WITH_TUNNEL=0

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Falta $ENV_FILE"
  echo "  cp tool/whatsapp_test/.env.example tool/whatsapp_test/.env.local"
  exit 1
fi

# Gera a chave app↔bridge se ainda não existir (não é segredo da Meta).
if ! grep -qE '^BRIDGE_API_KEY=.+' "$ENV_FILE"; then
  KEY="$(openssl rand -hex 32)"
  if grep -qE '^BRIDGE_API_KEY=' "$ENV_FILE"; then
    /usr/bin/sed -i '' "s|^BRIDGE_API_KEY=.*|BRIDGE_API_KEY=$KEY|" "$ENV_FILE"
  else
    printf '\nBRIDGE_API_KEY=%s\n' "$KEY" >> "$ENV_FILE"
  fi
  echo "BRIDGE_API_KEY gerada em .env.local"
fi

if ! grep -qE '^WHATSAPP_VERIFY_TOKEN=.+' "$ENV_FILE"; then
  VT="$(openssl rand -hex 24)"
  if grep -qE '^WHATSAPP_VERIFY_TOKEN=' "$ENV_FILE"; then
    /usr/bin/sed -i '' "s|^WHATSAPP_VERIFY_TOKEN=.*|WHATSAPP_VERIFY_TOKEN=$VT|" "$ENV_FILE"
  else
    printf '\nWHATSAPP_VERIFY_TOKEN=%s\n' "$VT" >> "$ENV_FILE"
  fi
  echo "WHATSAPP_VERIFY_TOKEN gerado em .env.local"
fi

echo "── diagnóstico ───────────────────────────────────────────────"
node "$HERE/doctor.mjs"

PORT="$(grep -E '^TEST_BRIDGE_PORT=' "$ENV_FILE" | cut -d= -f2 | tr -d '[:space:]')"
PORT="${PORT:-8787}"
BRIDGE_KEY="$(grep -E '^BRIDGE_API_KEY=' "$ENV_FILE" | cut -d= -f2- | tr -d '[:space:]')"
VERIFY_TOKEN="$(grep -E '^WHATSAPP_VERIFY_TOKEN=' "$ENV_FILE" | cut -d= -f2- | tr -d '[:space:]')"

echo "── subindo bridge local na porta $PORT ───────────────────────"
node "$HERE/server.mjs" &
BRIDGE_PID=$!

cleanup() {
  echo ""
  echo "── encerrando ──"
  [[ -n "${TUNNEL_PID:-}" ]] && kill "$TUNNEL_PID" 2>/dev/null || true
  kill "$BRIDGE_PID" 2>/dev/null || true
  wait 2>/dev/null || true
}
trap cleanup EXIT INT TERM

for _ in $(seq 1 60); do
  if curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then break; fi
  sleep 0.25
done

if ! curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then
  echo "bridge não subiu — veja o erro acima"
  exit 1
fi

if [[ "$WITH_TUNNEL" -eq 1 ]]; then
  if ! command -v cloudflared >/dev/null 2>&1; then
    echo "cloudflared não encontrado: brew install cloudflared"
    exit 1
  fi
  echo "── abrindo túnel público (trycloudflare) ─────────────────────"
  TUNNEL_LOG="$HERE/data/tunnel.log"
  mkdir -p "$HERE/data"
  cloudflared tunnel --url "http://127.0.0.1:$PORT" --no-autoupdate >"$TUNNEL_LOG" 2>&1 &
  TUNNEL_PID=$!

  PUBLIC_URL=""
  for _ in $(seq 1 120); do
    PUBLIC_URL="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$TUNNEL_LOG" | grep -vE '^https://(api|www)\.' | head -1 || true)"
    [[ -n "$PUBLIC_URL" ]] && break
    sleep 0.5
  done

  if [[ -z "$PUBLIC_URL" ]]; then
    echo "túnel não subiu — veja $TUNNEL_LOG"
    exit 1
  fi

  echo ""
  echo "══════════════════════════════════════════════════════════════"
  echo " COLE ISSO NO APP DASHBOARD DA META"
  echo "══════════════════════════════════════════════════════════════"
  echo " URL de callback : $PUBLIC_URL/"
  echo " Token de verificação : $VERIFY_TOKEN"
  echo ""
  echo " Assine o campo: messages"
  echo "══════════════════════════════════════════════════════════════"
  echo ""
  echo " App apontando para o bridge local:"
  echo "   --dart-define=WHATSAPP_BRIDGE_ENDPOINT=http://127.0.0.1:$PORT"
  echo "   --dart-define=WHATSAPP_BRIDGE_KEY=$BRIDGE_KEY"
  echo ""
  echo " Deixe este terminal aberto. Ctrl+C encerra tudo."
else
  echo ""
  echo "App: --dart-define=WHATSAPP_BRIDGE_ENDPOINT=http://127.0.0.1:$PORT"
  echo "     --dart-define=WHATSAPP_BRIDGE_KEY=$BRIDGE_KEY"
fi

wait "$BRIDGE_PID"
