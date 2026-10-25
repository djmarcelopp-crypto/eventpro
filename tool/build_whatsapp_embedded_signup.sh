#!/usr/bin/env bash
# D1.3 — compila o OPPER PRO com o Embedded Signup armado, sem armar registro.
#
# Roda o pré-voo primeiro: se `config_id` ou URL estiverem errados, nada é
# compilado. É de propósito — uma build com valor torto só gasta tempo e
# produz um app que falha na cara do usuário.
#
# O que esta build NÃO faz:
#   • não define WHATSAPP_ALLOW_REGISTER  → botão de registro nasce bloqueado;
#   • não executa REGISTER;
#   • não faz deploy nem toca em Supabase/secrets.
#
# Uso:
#   tool/build_whatsapp_embedded_signup.sh <CONFIG_ID> <RETURN_PAGE_URL>

set -euo pipefail

cd "$(dirname "$0")/.."

if [[ $# -ne 2 ]]; then
  printf 'uso: tool/build_whatsapp_embedded_signup.sh <CONFIG_ID> <RETURN_PAGE_URL>\n' >&2
  exit 1
fi

CONFIG_ID="$1"
RETURN_URL="$2"

tool/whatsapp_signup_preflight.sh "$CONFIG_ID" "$RETURN_URL"

APP_ID='1061129130067263'
PHONE_ID='1287165577816965'

printf '\nCompilando (macOS, release)...\n'
flutter build macos \
  --dart-define=WHATSAPP_SIGNUP_APP_ID="$APP_ID" \
  --dart-define=WHATSAPP_SIGNUP_CONFIG_ID="$CONFIG_ID" \
  --dart-define=WHATSAPP_SIGNUP_RETURN_PAGE_URL="$RETURN_URL" \
  --dart-define=WHATSAPP_PHONE_NUMBER_ID="$PHONE_ID"

printf '\nBuild concluída.\n'
printf 'Abra: build/macos/Build/Products/Release/eventpro.app\n\n'
cat <<'EOF'
No app: WhatsApp → Conectar WhatsApp → Iniciar autorização.
Espere: navegador abre a página do Cloudflare Pages (não o facebook.com).

Marco de hoje: a tela deve mostrar "Ativos autorizados" com
  WABA 1804723044302346 · número 1287165577816965 · Business App = sim
sem nada ser registrado.
EOF
