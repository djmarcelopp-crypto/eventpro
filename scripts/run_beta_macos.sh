#!/usr/bin/env bash
# Executa o EventPRO Beta no macOS com a configuração real do DJ PRO AI.
#
# A configuração é lida de env.beta.json (arquivo local NÃO versionado):
#   cp env.beta.json.example env.beta.json
#   preencha DJPROAI_SECRET com o mesmo valor definido no servidor:
#     supabase secrets set DJPROAI_SECRET=<app-shared-secret>
#   DJPROAI_ENDPOINT já vem preenchido com a URL pública da Edge Function
#   djproai-model (não é segredo).
#
# Sem env.beta.json o app abre normalmente e o PLAY falha de forma segura:
# conversa casual recebe o fallback conversacional local, sem vazar
# credenciais nem exibir diagnósticos técnicos.
set -euo pipefail
cd "$(dirname "$0")/.."

ARGS=(-d macos)
if [[ -f env.beta.json ]]; then
  ARGS+=(--dart-define-from-file=env.beta.json)
  echo "DJ PRO AI configurado via env.beta.json."
else
  echo "Aviso: env.beta.json ausente — PLAY sem modelo real (fallback local)."
fi

exec flutter run "${ARGS[@]}"
