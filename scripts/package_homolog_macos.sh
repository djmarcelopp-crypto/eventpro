#!/usr/bin/env bash
# Empacota uma build de HOMOLOGAÇÃO do macOS com identidade isolada.
#
# Regra de ouro: a build de homologação NUNCA usa o bundle id oficial
# (`com.example.eventpro`). É o bundle id que decide qual container do App
# Sandbox o app enxerga — e, portanto, qual banco ele abre. Uma homologação com
# o id oficial abriria o banco real do usuário.
#
# Uso:
#   scripts/package_homolog_macos.sh 114
#   scripts/package_homolog_macos.sh 114 --release
#   scripts/package_homolog_macos.sh 118 --release recibos   # rótulo opcional na pasta
#
# O script:
#   1. troca PRODUCT_NAME e PRODUCT_BUNDLE_IDENTIFIER temporariamente;
#   2. compila com env.beta.json (modelo real) e demais envs presentes;
#   3. verifica que endpoint/credencial entraram no binário;
#   4. restaura AppInfo.xcconfig e confere o SHA-256 original;
#   5. copia o .app para ~/OPPERAI-OFICIAL/HOMOLOGACAO/<versão do pubspec>+<build>/.
set -euo pipefail
cd "$(dirname "$0")/.."

BUILD="${1:-}"
MODE="${2:---debug}"
LABEL="${3:-}"

if [[ -z "$BUILD" || ! "$BUILD" =~ ^[0-9]+$ ]]; then
  echo "uso: $0 <build> [--debug|--release] [rótulo]" >&2
  exit 2
fi
if [[ "$MODE" != "--debug" && "$MODE" != "--release" ]]; then
  echo "modo inválido: $MODE (use --debug ou --release)" >&2
  exit 2
fi
if [[ ! -f env.beta.json ]]; then
  echo "ERRO: env.beta.json ausente — a build cairia no reasoner local." >&2
  exit 1
fi

APPINFO="macos/Runner/Configs/AppInfo.xcconfig"
APP_NAME="OPPER PRO HOMOLOG $BUILD"
BUNDLE_ID="com.example.eventpro.homolog$BUILD"
APP_VERSION=$(python3 -c "import re;print(re.search(r'^version:\s*([0-9.]+)',open('pubspec.yaml').read(),re.M).group(1))")
DEST="$HOME/OPPERAI-OFICIAL/HOMOLOGACAO/${LABEL:+$LABEL-}$APP_VERSION+$BUILD"
ORIGINAL_HASH=$(shasum -a 256 "$APPINFO" | awk '{print $1}')
BACKUP=$(mktemp)
cp "$APPINFO" "$BACKUP"

restore_appinfo() {
  cp "$BACKUP" "$APPINFO"
  rm -f "$BACKUP"
  local restored
  restored=$(shasum -a 256 "$APPINFO" | awk '{print $1}')
  if [[ "$restored" != "$ORIGINAL_HASH" ]]; then
    echo "ERRO: AppInfo.xcconfig não voltou ao conteúdo original." >&2
  else
    echo "AppInfo.xcconfig restaurado (sha256 $restored)."
  fi
}
trap restore_appinfo EXIT

echo "Identidade da homologação: $APP_NAME / $BUNDLE_ID / build $BUILD"
sed -i '' "s/^PRODUCT_NAME = .*/PRODUCT_NAME = $APP_NAME/" "$APPINFO"
sed -i '' "s/^PRODUCT_BUNDLE_IDENTIFIER = .*/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID/" "$APPINFO"

ARGS=(build macos "$MODE" --build-name="$APP_VERSION" "--build-number=$BUILD"
  --dart-define-from-file=env.beta.json)
for extra in env.alibaba.json env.image.json; do
  [[ -f "$extra" ]] && ARGS+=("--dart-define-from-file=$extra")
done

flutter "${ARGS[@]}"

PRODUCTS="build/macos/Build/Products"
CONFIG=$([[ "$MODE" == "--release" ]] && echo Release || echo Debug)
BUILT=""
for candidate in "$PRODUCTS/$CONFIG"/*.app; do
  [[ -d "$candidate" ]] || continue
  candidate_bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" \
    "$candidate/Contents/Info.plist" 2>/dev/null || true)
  if [[ "$candidate_bundle" == "$BUNDLE_ID" ]]; then
    BUILT="$candidate"
    break
  fi
done
if [[ -z "$BUILT" ]]; then
  echo "ERRO: nenhum .app com bundle $BUNDLE_ID em $PRODUCTS/$CONFIG" >&2
  exit 1
fi

# GUARDA DE CONFIGURAÇÃO — um build sem o endpoint cai silenciosamente no
# reasoner determinístico e o DJ PRO AI nunca cria orçamento por conversa.
ENDPOINT=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_ENDPOINT',''))")
SECRET=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_SECRET',''))")
ARTIFACT_DIR="$BUILT/Contents/Frameworks/App.framework"
if [[ ! -d "$ARTIFACT_DIR" ]]; then
  echo "ERRO: App.framework não encontrado para verificação." >&2
  exit 1
fi
# Debug carrega o Dart em `kernel_blob.bin`; release, no binário `App`.
# A credencial pode estar em qualquer um deles — procurar no framework inteiro.
for value in "$ENDPOINT" "$SECRET"; do
  if ! grep -a -r -q -F "$value" "$ARTIFACT_DIR"; then
    echo "ERRO: credencial do DJ PRO AI ausente em $ARTIFACT_DIR." >&2
    exit 1
  fi
done
ARTIFACT=$(grep -a -r -l -F "$ENDPOINT" "$ARTIFACT_DIR" | head -1)
echo "Configuração verificada no binário: $ARTIFACT"

# Copia ANTES de restaurar (o nome do .app já é o de homologação).
mkdir -p "$DEST"
rm -rf "$DEST/$APP_NAME.app"
ditto "$BUILT" "$DEST/$APP_NAME.app"

BIN_SHA=$(shasum -a 256 "$ARTIFACT" | awk '{print $1}')
BIN_NAME=$(basename "$ARTIFACT")
ACTUAL_BUNDLE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" \
  "$DEST/$APP_NAME.app/Contents/Info.plist")
ACTUAL_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" \
  "$DEST/$APP_NAME.app/Contents/Info.plist")
ACTUAL_NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" \
  "$DEST/$APP_NAME.app/Contents/Info.plist")

if [[ "$ACTUAL_BUNDLE" != "$BUNDLE_ID" ]]; then
  echo "ERRO: bundle id do artefato é $ACTUAL_BUNDLE (esperado $BUNDLE_ID)." >&2
  exit 1
fi

cat > "$DEST/VERSAO.txt" <<EOF
$APP_NAME — versão $ACTUAL_NAME build $ACTUAL_BUILD
Bundle: $ACTUAL_BUNDLE
Artefato: $DEST/$APP_NAME.app
App.framework/$BIN_NAME SHA-256: $BIN_SHA
Container esperado: ~/Library/Containers/$ACTUAL_BUNDLE/
Banco oficial NÃO é alcançado por esta build (bundle id isolado).
EOF

echo
echo "Artefato pronto: $DEST/$APP_NAME.app"
echo "Bundle: $ACTUAL_BUNDLE · versão $ACTUAL_NAME+$ACTUAL_BUILD"
echo "App.framework/$BIN_NAME sha256: $BIN_SHA"
echo "VERSAO.txt: $DEST/VERSAO.txt"
