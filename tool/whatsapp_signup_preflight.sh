#!/usr/bin/env bash
# D1.3 — pré-voo do Embedded Signup do WhatsApp.
#
# Valida, ANTES de compilar, os três insumos que vêm da Meta:
#   1. `config_id` (numérico, ~15 dígitos)
#   2. URL HTTPS da página de retorno (estável, sem query, com barra final)
#   3. a página publicada responde e é a página certa
#
# Falha cedo e com mensagem acionável: cada erro aponta o que corrigir e onde.
# Não compila, não faz deploy, não toca a Meta com credencial nenhuma.
#
# Uso:
#   tool/whatsapp_signup_preflight.sh <CONFIG_ID> <RETURN_PAGE_URL>

set -euo pipefail

_readonly_marker='Ativação do WhatsApp'
readonly EXPECTED_APP_ID='1061129130067263'
readonly EXPECTED_PHONE_ID='1287165577816965'

fail() {
  printf '\n\033[31m✗ %s\033[0m\n' "$1" >&2
  shift
  for line in "$@"; do printf '  %s\n' "$line" >&2; done
  exit 1
}

ok() { printf '\033[32m✓\033[0m %s\n' "$1"; }
warn() { printf '\033[33m!\033[0m %s\n' "$1"; }

CONFIG_ID="${1:-}"
RETURN_URL="${2:-}"

if [[ -z "$CONFIG_ID" || -z "$RETURN_URL" ]]; then
  fail "Faltam argumentos." \
    "uso: tool/whatsapp_signup_preflight.sh <CONFIG_ID> <RETURN_PAGE_URL>" \
    "ex.: tool/whatsapp_signup_preflight.sh 123456789012345 https://opperpro-whatsapp-signup.pages.dev/"
fi

printf 'Pré-voo do WhatsApp Embedded Signup\n'
printf '  app_id  %s\n' "$EXPECTED_APP_ID"
printf '  numb.   %s\n\n' "$EXPECTED_PHONE_ID"

# ---------------------------------------------------------------- config_id
[[ "$CONFIG_ID" =~ ^[0-9]{10,20}$ ]] || fail \
  "config_id inválido: '$CONFIG_ID'" \
  "Precisa ser só dígitos (10 a 20). Copie o 'ID da configuração' da tela do modelo." \
  "Se veio com letras, você copiou o nome ou a URL, não o ID."
ok "config_id: formato válido ($CONFIG_ID)"

# ------------------------------------------------------------------- a URL
[[ "$RETURN_URL" =~ ^https:// ]] || fail \
  "A URL precisa ser https://" \
  "A Meta recusa http:// em redirect_uri. Cloudflare Pages já entrega https."
[[ "$RETURN_URL" != *"?"* ]] || fail \
  "A URL não pode conter query string: $RETURN_URL" \
  "A Meta anexa ?code=... na volta; query pré-existente gera URL inválida."
if [[ "$RETURN_URL" != */ ]]; then
  fail "A URL precisa terminar com '/': $RETURN_URL" \
    "A barra precisa ser idêntica à cadastrada em Valid OAuth Redirect URIs."
fi
[[ "$RETURN_URL" != *" " ]] || fail "A URL tem espaço: remova."
ok "URL: formato válido ($RETURN_URL)"

HOST="${RETURN_URL#https://}"
HOST="${HOST%%/*}"
printf '  host: %s\n' "$HOST"

# ------------------------------------------------- a página está publicada?
if ! command -v curl >/dev/null 2>&1; then
  warn "curl não encontrado: pulando verificação da página publicada."
else
  BODY_FILE="$(mktemp)"
  CURL_OPTS=(-sS -L --max-time 20)
  # Só para verificação local: certificado autoassinado em 127.0.0.1.
  if [[ "${PREFLIGHT_INSECURE:-0}" == "1" ]]; then CURL_OPTS+=(--insecure); fi
  CODE="$(curl "${CURL_OPTS[@]}" -o "$BODY_FILE" -w '%{http_code}' "$RETURN_URL" 2>/dev/null || true)"
  CODE="${CODE:-000}"
  if [[ "$CODE" != "200" ]]; then
    rm -f "$BODY_FILE"
    fail "A página não respondeu 200 (recebido: $CODE) em $RETURN_URL" \
      "404 → o index.html não está na raiz do projeto publicado." \
      "000 → conexão falhou: confira a URL no navegador."
  fi
  if ! grep -q "$_readonly_marker" "$BODY_FILE"; then
    rm -f "$BODY_FILE"
    fail "A URL responde, mas não é a página de retorno do OPPER PRO." \
      "Esperado encontrar: '$_readonly_marker'." \
      "Você publicou a pasta certa? Descompactou mantendo index.html na raiz?"
  fi
  if ! grep -q "WA_EMBEDDED_SIGNUP" "$BODY_FILE"; then
    rm -f "$BODY_FILE"
    fail "A página publicada não tem o listener do Embedded Signup." \
      "Versão antiga/errada do arquivo. Republique docs/hosting/whatsapp-signup-return."
  fi
  rm -f "$BODY_FILE"
  ok "página publicada responde e é a correta"
fi

# ------------------------------------------------------------------ resumo
cat <<EOF

Pronto para compilar. Comando:

flutter build macos \\
  --dart-define=WHATSAPP_SIGNUP_APP_ID=$EXPECTED_APP_ID \\
  --dart-define=WHATSAPP_SIGNUP_CONFIG_ID=$CONFIG_ID \\
  --dart-define=WHATSAPP_SIGNUP_RETURN_PAGE_URL=$RETURN_URL \\
  --dart-define=WHATSAPP_PHONE_NUMBER_ID=$EXPECTED_PHONE_ID

Ou, direto: tool/build_whatsapp_embedded_signup.sh $CONFIG_ID $RETURN_URL

Antes de abrir o app, confirme no App Dashboard:
  • Valid OAuth Redirect URIs contém exatamente: $RETURN_URL
  • App Domains contém: $HOST
EOF
