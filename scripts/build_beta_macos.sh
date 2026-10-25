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

# Geração de imagem (Alibaba Cloud) — adapter mantido isolado. Arquivo separado
# e NÃO versionado: a chave real vive só em env.alibaba.json.
if [[ -f env.alibaba.json ]]; then
  ARGS+=(--dart-define-from-file=env.alibaba.json)
  echo "Alibaba configurado via env.alibaba.json (custo conforme a flag)."
fi

# Geração de imagem (provedor + custo). PRIMÁRIO: OpenAI via backend seguro.
# Este arquivo NÃO contém chave de fornecedor — a chave da OpenAI vive só no
# backend (Edge Function djproai-image). Arquivo NÃO versionado.
if [[ -f env.image.json ]]; then
  ARGS+=(--dart-define-from-file=env.image.json)
  echo "Geração de imagem configurada via env.image.json (custo conforme a flag)."
else
  echo "Aviso: env.image.json ausente — imagem em modo conceitual (sem custo)."
fi

flutter "${ARGS[@]}"

# GUARDA DE CONFIGURAÇÃO (FASE 4F) — um build compilado sem DJPROAI_ENDPOINT
# não falha: ele cai silenciosamente no `DeterministicAgentReasoner`, que não
# conhece `create_quote` nem `search_catalog`. O chat continua respondendo, e
# a criação de orçamento por conversa simplesmente nunca acontece — foi assim
# que as builds 111 e 112 foram entregues. Verificar o artefato depois do build
# é a única prova de que a configuração realmente entrou no binário.
if [[ -f env.beta.json ]]; then
  ENDPOINT=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_ENDPOINT',''))")
  SECRET=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_SECRET',''))")
  if [[ -z "$ENDPOINT" || -z "$SECRET" ]]; then
    echo "ERRO: env.beta.json existe, mas DJPROAI_ENDPOINT/DJPROAI_SECRET estão vazios." >&2
    exit 1
  fi
  ARTIFACT=$(find build/macos/Build/Products -path "*.app/Contents/Frameworks/App.framework/*" \
    -type f \( -name App -o -name kernel_blob.bin \) | head -1)
  if [[ -z "$ARTIFACT" ]]; then
    echo "ERRO: artefato do app não encontrado para verificação." >&2
    exit 1
  fi
  if ! grep -a -q -F "$ENDPOINT" "$ARTIFACT"; then
    echo "ERRO: DJPROAI_ENDPOINT não está compilado em $ARTIFACT." >&2
    echo "O app cairia no reasoner determinístico e não criaria orçamentos." >&2
    exit 1
  fi
  if ! grep -a -q -F "$SECRET" "$ARTIFACT"; then
    echo "ERRO: DJPROAI_SECRET não está compilado em $ARTIFACT." >&2
    exit 1
  fi
  echo "Verificado: endpoint e credencial do DJ PRO AI compilados no artefato."
fi
