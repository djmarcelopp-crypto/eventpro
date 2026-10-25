#!/usr/bin/env bash
# HOMOLOGAÇÃO VISUAL ISOLADA DA AGENDA — "Agenda Inteligente em Preto e Dourado".
#
# Abre o app com um BUNDLE IDENTIFIER PRÓPRIO e um BANCO CÓPIA em container
# separado. O banco oficial nunca é aberto: nenhuma migração, escrita ou seed
# toca os dados reais. O AppInfo.xcconfig é restaurado por hash na saída.
set -euo pipefail
cd "$(dirname "$0")/.."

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

sed -i '' "s/^PRODUCT_NAME = .*/PRODUCT_NAME = Opper Pro Agenda/" "$APPINFO"
sed -i '' "s/^PRODUCT_BUNDLE_IDENTIFIER = .*/PRODUCT_BUNDLE_IDENTIFIER = com.example.eventpro.agendahml/" "$APPINFO"

OFFICIAL_DB="$HOME/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite"
HML_DB="$HOME/Library/Containers/com.example.eventpro.agendahml/Data/Library/Application Support/com.example.eventpro.agendahml/eventpro/db/eventpro.sqlite"

if [[ ! -f "$HML_DB" ]]; then
  mkdir -p "$(dirname "$HML_DB")"
  # CÓPIA do conteúdo oficial (somente leitura na origem). O container de
  # homologação pode migrar/escrever à vontade — nunca o banco real.
  sqlite3 "file:$OFFICIAL_DB?mode=ro" ".backup '$HML_DB'"
  echo "Banco de homologação semeado a partir de cópia do oficial."
fi
echo -n "user_version do banco de homologação: "
sqlite3 "$HML_DB" "PRAGMA user_version;"

flutter build macos --debug 2>&1 | tail -6

APP="build/macos/Build/Products/Debug/Opper Pro Agenda.app"
if [[ ! -d "$APP" ]]; then
  echo "App não encontrado em $APP" >&2
  exit 1
fi
open "$APP"
echo "App iniciado: $APP"
