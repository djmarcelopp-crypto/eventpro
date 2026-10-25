#!/usr/bin/env bash
# D1.4 — preenche o .env.local sem expor os valores no terminal nem no chat.
#
#   bash tool/whatsapp_test/fill_env.sh
#
# A entrada é oculta (read -s). Nada é ecoado, nada vai para o histórico do
# shell e o arquivo resultante é ignorado pelo git.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$HERE/.env.local"

[[ -f "$ENV_FILE" ]] || { cp "$HERE/.env.example" "$ENV_FILE"; echo "criado .env.local"; }

set_env() {
  local key="$1" value="$2"
  if grep -qE "^$key=" "$ENV_FILE"; then
    /usr/bin/sed -i '' "s|^$key=.*|$key=$value|" "$ENV_FILE"
  else
    printf '\n%s=%s\n' "$key" "$value" >> "$ENV_FILE"
  fi
}

ask() {
  local key="$1" label="$2" hint="$3" value=""
  echo ""
  echo "── $label"
  [[ -n "$hint" ]] && echo "   $hint"
  printf '   valor (invisível): '
  read -rs value
  echo ""
  if [[ -z "$value" ]]; then
    echo "   (vazio — mantido como está)"
    return 0
  fi
  # Espaço/quebra de linha colada junto é a causa nº 1 de erro 401 da Meta.
  value="$(printf '%s' "$value" | tr -d '[:space:]' | sed 's/^Bearer//I')"
  set_env "$key" "$value"
  echo "   gravado ($(printf '%s' "$value" | wc -c | tr -d ' ') chars)"
}

echo "Preencha a partir de: developers.facebook.com/apps/1061129130067263"
echo "  → WhatsApp → Teste / Configuração da API"

ask WHATSAPP_PHONE_NUMBER_ID "Phone Number ID do número de TESTE" "só dígitos; NÃO é o número comercial"
ask WHATSAPP_ACCESS_TOKEN "Token de acesso (temporário, ~24 h)" "cole sem 'Bearer'"
ask WHATSAPP_APP_SECRET "Chave secreta do app" "Configurações do app → Básico → Chave secreta"
ask TEST_RECIPIENT "Seu celular de teste" "E.164 sem '+', ex.: 5567999999999 — precisa estar na lista de destinatários autorizados"

echo ""
echo "── diagnóstico ──"
node "$HERE/doctor.mjs"
