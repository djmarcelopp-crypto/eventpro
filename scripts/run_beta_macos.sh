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

# Geração de imagem (Alibaba Cloud) — adapter mantido isolado. Arquivo separado
# e NÃO versionado:
#   cp env.alibaba.json.example env.alibaba.json   # e preencha a chave local
# A geração paga só é habilitada com ALIBABA_CLOUD_PAID_GENERATION=true.
if [[ -f env.alibaba.json ]]; then
  ARGS+=(--dart-define-from-file=env.alibaba.json)
  echo "Alibaba configurado via env.alibaba.json (custo conforme a flag)."
fi

# Geração de imagem (provedor + custo). PRIMÁRIO: OpenAI via backend seguro.
# Este arquivo NÃO contém chave de fornecedor — a chave da OpenAI vive só no
# backend (Edge Function djproai-image). Arquivo NÃO versionado:
#   cp env.image.json.example env.image.json
# Sem IMAGE_PAID_GENERATION=true o app usa o preview conceitual (sem custo).
if [[ -f env.image.json ]]; then
  ARGS+=(--dart-define-from-file=env.image.json)
  echo "Geração de imagem configurada via env.image.json (custo conforme a flag)."
else
  echo "Aviso: env.image.json ausente — imagem em modo conceitual (sem custo)."
fi

exec flutter run "${ARGS[@]}"
