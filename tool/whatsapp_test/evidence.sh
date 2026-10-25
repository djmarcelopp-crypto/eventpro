#!/usr/bin/env bash
# D1.4 — gera a evidência do laço vivo do app, do zero.
#
# Sobe o bridge com estado LIMPO, roda `flutter test` no teste de laço vivo,
# fotografa o estado final e encerra tudo. Não toca na Meta, no Supabase nem
# no banco real do app: o teste usa banco temporário e o bridge sobe em modo
# seco (`TEST_BRIDGE_DRY_REPLY=1`).
#
#   bash tool/whatsapp_test/evidence.sh [arquivo_de_saida]

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
OUT="${1:-$ROOT/.homolog_evidence/whatsapp_teste_20261025/05_laco_vivo_app.txt}"
ENV_FILE="$HERE/data/harness.env"
STATE="$HERE/data/harness-state.json"

[[ -f "$ENV_FILE" ]] || {
  # Credenciais SINTÉTICAS: o harness nunca fala com a Meta. Só a chave
  # app↔bridge é reaproveitada do .env.local, para que a build de teste
  # (que tem essa chave embutida) consiga falar com este bridge.
  mkdir -p "$HERE/data"
  REAL_KEY="$(grep -E '^BRIDGE_API_KEY=' "$HERE/.env.local" 2>/dev/null | cut -d= -f2- || true)"
  [[ -n "$REAL_KEY" ]] || REAL_KEY="$(openssl rand -hex 32)"
  cat > "$ENV_FILE" <<ENVEOF
# Gerado por evidence.sh — credenciais SINTÉTICAS do harness.
# Nunca use este arquivo para falar com a Meta.
WHATSAPP_VERIFY_TOKEN=harness-verify-$(openssl rand -hex 8)
WHATSAPP_APP_SECRET=harness-app-secret-$(openssl rand -hex 16)
WHATSAPP_ACCESS_TOKEN=harness-access-token-$(openssl rand -hex 24)
WHATSAPP_PHONE_NUMBER_ID=111222333444555
BRIDGE_API_KEY=$REAL_KEY
TEST_BRIDGE_PORT=8787
TEST_BRIDGE_DRY_REPLY=1
TEST_BRIDGE_STATE_FILE=$HERE/data/harness-state.json
TEST_RECIPIENT=5551999998888
ENVEOF
  echo "harness.env criado (credenciais sintéticas)"
}

BRIDGE_KEY="$(grep -E '^BRIDGE_API_KEY=' "$ENV_FILE" | cut -d= -f2-)"
APP_SECRET="$(grep -E '^WHATSAPP_APP_SECRET=' "$ENV_FILE" | cut -d= -f2-)"
PORT="$(grep -E '^TEST_BRIDGE_PORT=' "$ENV_FILE" | cut -d= -f2-)"

# Porta ocupada é a causa de evidência falsa: o teste falaria com um bridge
# antigo (com estado e contadores de outra execução) e o relatório mentiria.
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "porta $PORT já está em uso — encerre o processo antes de gerar evidência"
  lsof -nP -iTCP:"$PORT" -sTCP:LISTEN | tail -n +1
  exit 1
fi

# Estado limpo: sem isso a evidência misturaria execuções anteriores.
rm -f "$STATE" "$HERE/data/outbound_dryrun.json"

TEST_BRIDGE_ENV_FILE="$ENV_FILE" node "$HERE/server.mjs" >"$HERE/data/harness-bridge.log" 2>&1 &
BRIDGE_PID=$!
trap 'kill "$BRIDGE_PID" 2>/dev/null || true' EXIT INT TERM

for _ in $(seq 1 60); do
  curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 && break
  sleep 0.25
done
curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 || {
  echo "bridge não subiu:"; tail -5 "$HERE/data/harness-bridge.log"; exit 1
}

# Confirma que quem responde é o processo que este script subiu, e que o
# estado começou zerado (senão os contadores do relatório não são desta rodada).
START_SUMMARY="$(curl -s -H "Authorization: Bearer $BRIDGE_KEY" "http://127.0.0.1:$PORT/_state")"
if ! printf '%s' "$START_SUMMARY" | grep -q '"inbound":0'; then
  echo "estado inicial não está zerado — evidência seria enganosa:"
  echo "$START_SUMMARY"
  exit 1
fi

mkdir -p "$(dirname "$OUT")"
{
  echo "== D1.4 — laço vivo do OPPER PRO: webhook → Drift → aprovação → envio =="
  echo "data: $(date '+%Y-%m-%d %H:%M:%S')"
  echo "bridge: http://127.0.0.1:$PORT (modo seco — nada sai para a Meta)"
  echo "banco: temporário (o banco real do app não é tocado)"
  echo
  echo "########## execução do teste ##########"
  cd "$ROOT"
  WHATSAPP_TEST_BRIDGE="http://127.0.0.1:$PORT" \
  WHATSAPP_TEST_BRIDGE_KEY="$BRIDGE_KEY" \
  WHATSAPP_TEST_APP_SECRET="$APP_SECRET" \
    flutter test tool/whatsapp_test/app_loop_test.dart 2>&1 | sed 's/\x1b\[[0-9;]*m//g'
  echo
  echo "########## estado final do bridge (sem dado sensível) ##########"
  curl -s -H "Authorization: Bearer $BRIDGE_KEY" "http://127.0.0.1:$PORT/_state"
  echo
  echo
  echo "########## prova de que a Graph API não foi chamada ##########"
  echo "URLs registradas no modo seco (destinatário mascarado):"
  node -e "
    const fs=require('fs');
    const p='$HERE/data/outbound_dryrun.json';
    if(!fs.existsSync(p)){console.log('  (nenhum envio registrado)');process.exit(0)}
    for(const e of JSON.parse(fs.readFileSync(p,'utf8'))) console.log('  '+e.at+'  to='+e.to+'  chars='+e.textLength+'  '+e.url);
  "
} >"$OUT" 2>&1

kill "$BRIDGE_PID" 2>/dev/null || true
trap - EXIT INT TERM

echo "evidência em: $OUT"
tail -20 "$OUT"
