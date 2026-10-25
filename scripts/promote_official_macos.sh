#!/usr/bin/env bash
# Promove uma build ao aplicativo OFICIAL do macOS — com backup e rollback.
#
# Esta é a única etapa que toca o app do dia a dia (`~/OPPERAI-OFICIAL/OPPERAI.app`)
# e, por consequência, o banco oficial. Por isso ela exige `--confirm` e faz
# backup ANTES de qualquer escrita.
#
# Diferença essencial em relação à homologação: a build oficial usa o bundle id
# `com.example.eventpro`. Copiar um `.app` de homologação para o lugar do
# oficial NÃO promove nada: ele carrega outro bundle id, logo outro container e
# outro banco. Promover é RECOMPILAR com a identidade oficial.
#
# Uso:
#   scripts/promote_official_macos.sh --build 114 --confirm
#
# Pré-requisitos:
#   * `flutter analyze` e `flutter test` verdes;
#   * homologação da build equivalente aprovada pelo proprietário;
#   * env.beta.json presente (o build é abortado sem as credenciais).
set -euo pipefail
cd "$(dirname "$0")/.."

BUILD=""
CONFIRMED=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --build) BUILD="${2:-}"; shift 2 ;;
    --confirm) CONFIRMED=true; shift ;;
    *) echo "argumento desconhecido: $1" >&2; exit 2 ;;
  esac
done

if [[ ! "$BUILD" =~ ^[0-9]+$ ]]; then
  echo "uso: $0 --build <numero> --confirm" >&2
  exit 2
fi
if [[ "$CONFIRMED" != true ]]; then
  echo "Recusado: promoção exige --confirm explícito." >&2
  echo "Rode primeiro a homologação: scripts/package_homolog_macos.sh $BUILD" >&2
  exit 1
fi

OFFICIAL_DIR="$HOME/OPPERAI-OFICIAL"
OFFICIAL_APP="$OFFICIAL_DIR/OPPERAI.app"
DB="$HOME/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite"
STAMP=$(date +%Y-%m-%d-%H%M)
BACKUP="$OFFICIAL_DIR/BACKUPS/PRE-PROMOCAO-0.3.8+$BUILD-$STAMP"

# ---------------------------------------------------------------- salvaguardas
if [[ ! -d "$OFFICIAL_APP" ]]; then
  echo "ERRO: app oficial não encontrado em $OFFICIAL_APP" >&2
  exit 1
fi
[[ -f env.beta.json ]] || { echo "ERRO: env.beta.json ausente" >&2; exit 1; }

mkdir -p "$BACKUP"
ditto "$OFFICIAL_APP" "$BACKUP/OPPERAI-ANTES.app"
if [[ -f "$DB" ]]; then
  cp "$DB" "$BACKUP/eventpro.sqlite"
  shasum -a 256 "$DB" | awk '{print $1"  eventpro.sqlite"}' > "$BACKUP/eventpro.sqlite.sha256"
fi
cat > "$BACKUP/IDENTIFICACAO.txt" <<EOF
Backup pré-promoção — $(date '+%Y-%m-%d %H:%M:%S %z')
Build promovida: 0.3.8+$BUILD
App anterior: $OFFICIAL_APP
App salvo: $BACKUP/OPPERAI-ANTES.app
Banco oficial: ${DB:-ausente}
Reverter:
  rm -rf "$OFFICIAL_APP"
  ditto "$BACKUP/OPPERAI-ANTES.app" "$OFFICIAL_APP"
  cp "$BACKUP/eventpro.sqlite" "$DB"
EOF
echo "Backup: $BACKUP"

# ------------------------------------------------------------------- build
PRODUCTS="build/macos/Build/Products"
rm -rf "$PRODUCTS"
RELEASE_ARGS=(build macos --release --build-name=0.3.8 "--build-number=$BUILD"
  --dart-define-from-file=env.beta.json)
for extra in env.alibaba.json env.image.json; do
  [[ -f "$extra" ]] && RELEASE_ARGS+=("--dart-define-from-file=$extra")
done
flutter "${RELEASE_ARGS[@]}"

BUILT=""
for candidate in "$PRODUCTS/Release"/*.app; do
  [[ -d "$candidate" ]] || continue
  candidate_bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" \
    "$candidate/Contents/Info.plist" 2>/dev/null || true)
  if [[ "$candidate_bundle" == "com.example.eventpro" ]]; then
    BUILT="$candidate"
    break
  fi
done
[[ -n "$BUILT" ]] || { echo "ERRO: .app oficial não encontrado em $PRODUCTS/Release" >&2; exit 1; }

# GUARDA DE CONFIGURAÇÃO — build sem credencial = DJ PRO AI morto em silêncio.
ENDPOINT=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_ENDPOINT',''))")
SECRET=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_SECRET',''))")
ARTIFACT_DIR="$BUILT/Contents/Frameworks/App.framework"
if [[ ! -d "$ARTIFACT_DIR" ]]; then
  echo "ERRO: App.framework não encontrado para verificação." >&2
  exit 1
fi
for value in "$ENDPOINT" "$SECRET"; do
  grep -a -r -q -F "$value" "$ARTIFACT_DIR" || {
    echo "ERRO: credencial do DJ PRO AI ausente no binário compilado." >&2
    exit 1
  }
done

BUNDLE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUILT/Contents/Info.plist")
if [[ "$BUNDLE" != "com.example.eventpro" ]]; then
  echo "ERRO: bundle id '$BUNDLE' não é o oficial — a promoção abriria outro banco." >&2
  exit 1
fi

# ------------------------------------------------------------------ instalação
STAGED="$OFFICIAL_DIR/.OPPERAI.app.novo"
rm -rf "$STAGED"
ditto "$BUILT" "$STAGED"
rm -rf "$OFFICIAL_APP"
mv "$STAGED" "$OFFICIAL_APP"

INSTALLED_BUNDLE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$OFFICIAL_APP/Contents/Info.plist")
INSTALLED_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$OFFICIAL_APP/Contents/Info.plist")
INSTALLED_BIN_SHA=$(shasum -a 256 \
  "$OFFICIAL_APP/Contents/Frameworks/App.framework/App" 2>/dev/null | awk '{print $1}' || true)

if [[ "$INSTALLED_BUNDLE" != "com.example.eventpro" || "$INSTALLED_BUILD" != "$BUILD" ]]; then
  echo "ERRO: instalação inconsistente ($INSTALLED_BUNDLE+$INSTALLED_BUILD)." >&2
  echo "Reverta com as instruções em $BACKUP/IDENTIFICACAO.txt" >&2
  exit 1
fi

cat >> "$BACKUP/IDENTIFICACAO.txt" <<EOF

Promoção concluída:
  Bundle: $INSTALLED_BUNDLE
  Build: $INSTALLED_BUILD
  App.framework/App SHA-256: ${INSTALLED_BIN_SHA:-n/d}
EOF

echo
echo "PROMOVIDO: 0.3.8+$INSTALLED_BUILD ($INSTALLED_BUNDLE)"
echo "Binário: $OFFICIAL_APP"
echo "Rollback: $BACKUP/IDENTIFICACAO.txt"
