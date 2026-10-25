#!/usr/bin/env bash
# Roda o teste de UI de clonagem com o bundle id de HOMOLOGAÇÃO 114.
# O AppInfo.xcconfig é trocado temporariamente e restaurado com verificação
# de hash — o app nunca abre o banco oficial.
set -euo pipefail
cd /Users/marcelodj/eventpro

APPINFO="macos/Runner/Configs/AppInfo.xcconfig"
ORIGINAL_HASH=$(shasum -a 256 "$APPINFO" | awk '{print $1}')
BACKUP=$(mktemp)
cp "$APPINFO" "$BACKUP"
restore() {
  cp "$BACKUP" "$APPINFO"
  rm -f "$BACKUP"
  local now
  now=$(shasum -a 256 "$APPINFO" | awk '{print $1}')
  if [[ "$now" != "$ORIGINAL_HASH" ]]; then
    echo "ERRO: AppInfo.xcconfig NÃO foi restaurado." >&2
  else
    echo "AppInfo.xcconfig restaurado (sha256 $now)."
  fi
}
trap restore EXIT

sed -i '' "s/^PRODUCT_NAME = .*/PRODUCT_NAME = Opper Pro Homolog 114/" "$APPINFO"
sed -i '' "s/^PRODUCT_BUNDLE_IDENTIFIER = .*/PRODUCT_BUNDLE_IDENTIFIER = com.example.eventpro.homolog114/" "$APPINFO"

# Ambiente isolado e repeatível: o container de homologação volta ao seed
# (cópia do banco ativo) antes de cada execução. O banco oficial nunca é aberto.
SEED="backups/clone-fix-20261020/homolog114-seed-from-pro112.sqlite"
CONTAINER_DB="$HOME/Library/Containers/com.example.eventpro.homolog114/Data/Library/Application Support/com.example.eventpro.homolog114/eventpro/db/eventpro.sqlite"
if [[ -f "$SEED" ]]; then
  mkdir -p "$(dirname "$CONTAINER_DB")"
  cp "$SEED" "$CONTAINER_DB"
  echo "Seed de homologação restaurado: $(shasum -a 256 "$CONTAINER_DB" | awk '{print $1}')"
fi

flutter test "${1:-integration_test/quote_clone_play_ui_test.dart}" \
  -d macos \
  --dart-define-from-file=env.beta.json \
  --dart-define-from-file=env.image.json \
  -r expanded
