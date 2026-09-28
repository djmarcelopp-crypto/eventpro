#!/usr/bin/env bash
# Empacota o EventPRO Beta para macOS com a configuração real do DJ PRO AI.
#
# Mesma regra de configuração do run_beta_macos.sh: a configuração é lida de
# env.beta.json (NÃO versionado). Sem o arquivo, o build roda sem o modelo
# real e o PLAY usa o fallback local.
set -euo pipefail
cd "$(dirname "$0")/.."

ARGS=(build macos --debug)
if [[ -f env.beta.json ]]; then
  ARGS+=(--dart-define-from-file=env.beta.json)
  echo "DJ PRO AI configurado via env.beta.json."
else
  echo "Aviso: env.beta.json ausente — build sem modelo real (fallback local)."
fi

exec flutter "${ARGS[@]}"
