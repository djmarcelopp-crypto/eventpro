#!/usr/bin/env bash
# Empacota uma entrega BETA do OPPER PRO para macOS com a identidade OFICIAL.
#
# Diferença em relação aos scripts existentes:
#   * `promote_official_macos.sh` SUBSTITUI o app Oficial (~/OPPERAI-OFICIAL/
#     OPPERAI.app). Uma entrega Beta não deve fazer isso: ela precisa ficar
#     disponível ao lado das anteriores, sem tocar em nada já entregue.
#   * `package_homolog_macos.sh` troca o bundle id para um container isolado
#     (útil para homologar, inútil para entregar).
#
# Este script compila com o bundle id oficial — `com.example.eventpro`, o mesmo
# container e o mesmo banco — e grava o artefato em uma pasta NOVA dentro de
# ATUALIZACOES/. Ele nunca sobrescreve: se a pasta já existir, aborta.
#
# Uso:
#   scripts/package_beta_macos.sh 0.3.9 115
#   scripts/package_beta_macos.sh 0.3.9 115 "OPPER PRO Beta 0.3.9"
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-}"
BUILD="${2:-}"
LABEL="${3:-OPPER PRO Beta $VERSION}"

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "uso: $0 <versao x.y.z> <build> [rotulo]" >&2
  exit 2
fi
if [[ ! "$BUILD" =~ ^[0-9]+$ ]]; then
  echo "uso: $0 <versao x.y.z> <build> [rotulo]" >&2
  exit 2
fi

DEST="$HOME/OPPERAI-OFICIAL/ATUALIZACOES/$VERSION+$BUILD"
if [[ -e "$DEST" ]]; then
  echo "ERRO: $DEST já existe — esta entrega não sobrescreve artefatos." >&2
  exit 1
fi

# ------------------------------------------------------- identidade oficial
APPINFO="macos/Runner/Configs/AppInfo.xcconfig"
APPDISPLAY="OPPER PRO"
BUNDLE_ID="com.example.eventpro"

grep -q "^PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID\$" "$APPINFO" || {
  echo "ERRO: bundle id oficial não está em $APPINFO — build abortado." >&2
  exit 1
}
[[ -f macos/Runner/Release.entitlements ]] || {
  echo "ERRO: Release.entitlements ausente." >&2
  exit 1
}
grep -q "com.apple.security.app-sandbox" macos/Runner/Release.entitlements || {
  echo "ERRO: App Sandbox não está habilitado no Release." >&2
  exit 1
}
[[ -f env.beta.json ]] || {
  echo "ERRO: env.beta.json ausente — o app cairia no reasoner local." >&2
  exit 1
}

# --------------------------------------------------------------- compilação
ARGS=(build macos --release "--build-name=$VERSION" "--build-number=$BUILD"
  --dart-define-from-file=env.beta.json)
for extra in env.alibaba.json env.image.json; do
  [[ -f "$extra" ]] && ARGS+=("--dart-define-from-file=$extra")
done

echo "Compilando $VERSION+$BUILD com a identidade oficial ($BUNDLE_ID)…"
flutter "${ARGS[@]}"

PRODUCTS="build/macos/Build/Products/Release"
BUILT=""
for candidate in "$PRODUCTS"/*.app; do
  [[ -d "$candidate" ]] || continue
  candidate_bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" \
    "$candidate/Contents/Info.plist" 2>/dev/null || true)
  if [[ "$candidate_bundle" == "$BUNDLE_ID" ]]; then
    BUILT="$candidate"
    break
  fi
done
[[ -n "$BUILT" ]] || {
  echo "ERRO: nenhum .app com bundle $BUNDLE_ID em $PRODUCTS" >&2
  exit 1
}

# ------------------------------------------------ guardas do artefato final
ENDPOINT=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_ENDPOINT',''))")
SECRET=$(python3 -c "import json;print(json.load(open('env.beta.json')).get('DJPROAI_SECRET',''))")
if [[ -z "$ENDPOINT" || -z "$SECRET" ]]; then
  echo "ERRO: DJPROAI_ENDPOINT/DJPROAI_SECRET vazios em env.beta.json." >&2
  exit 1
fi

FRAMEWORK="$BUILT/Contents/Frameworks/App.framework"
for value in "$ENDPOINT" "$SECRET"; do
  grep -a -r -q -F "$value" "$FRAMEWORK" || {
    echo "ERRO: credencial do DJ PRO AI ausente no binário compilado." >&2
    exit 1
  }
done

V_NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$BUILT/Contents/Info.plist")
V_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$BUILT/Contents/Info.plist")
V_BUNDLE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUILT/Contents/Info.plist")
V_BUNDLENAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleName" "$BUILT/Contents/Info.plist")
V_EXEC=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$BUILT/Contents/Info.plist")

[[ "$V_NAME" == "$VERSION" && "$V_BUILD" == "$BUILD" ]] || {
  echo "ERRO: artefato saiu $V_NAME+$V_BUILD (esperado $VERSION+$BUILD)." >&2
  exit 1
}
[[ "$V_BUNDLE" == "$BUNDLE_ID" ]] || {
  echo "ERRO: bundle id do artefato é $V_BUNDLE." >&2
  exit 1
}
[[ "$V_BUNDLENAME" == "$APPDISPLAY" ]] || {
  echo "ERRO: CFBundleName é '$V_BUNDLENAME' (esperado '$APPDISPLAY')." >&2
  exit 1
}

codesign -d --entitlements :- "$BUILT" 2>/dev/null \
  | grep -q "com.apple.security.app-sandbox" || {
  echo "ERRO: artefato sem App Sandbox nos entitlements." >&2
  exit 1
}

ARCHS=$(lipo -archs "$BUILT/Contents/MacOS/$V_EXEC" 2>/dev/null || true)
[[ "$ARCHS" == *arm64* && "$ARCHS" == *x86_64* ]] || {
  echo "ERRO: arquiteturas inesperadas ($ARCHS)." >&2
  exit 1
}

# ------------------------------------------------------------------ entrega
mkdir -p "$DEST"
ditto "$BUILT" "$DEST/$LABEL.app"

APP_BIN="$DEST/$LABEL.app/Contents/Frameworks/App.framework/Versions/A/App"
EXEC_BIN="$DEST/$LABEL.app/Contents/MacOS/$V_EXEC"
APP_SHA=$(shasum -a 256 "$APP_BIN" | awk '{print $1}')
EXEC_SHA=$(shasum -a 256 "$EXEC_BIN" | awk '{print $1}')
SIGN_INFO=$(codesign -dv --verbose=2 "$DEST/$LABEL.app" 2>&1 | grep -E "Identifier|Format|Signature|TeamIdentifier" || true)

{
  echo "$APP_SHA  App.framework/Versions/A/App"
  echo "$EXEC_SHA  Contents/MacOS/$V_EXEC"
} > "$DEST/SHA256.txt"

cat > "$DEST/VERSAO.txt" <<EOF
$LABEL — versão $V_NAME build $V_BUILD
Bundle: $V_BUNDLE
App: $DEST/$LABEL.app
Arquiteturas: $ARCHS
App.framework/App SHA-256: $APP_SHA
Executável ($V_EXEC) SHA-256: $EXEC_SHA
Container (mesmo banco do Oficial): ~/Library/Containers/$V_BUNDLE/
EOF

echo
echo "Artefato pronto: $DEST/$LABEL.app"
echo "Versão $V_NAME+$V_BUILD · bundle $V_BUNDLE · $ARCHS"
echo "SHA-256 (App.framework/App): $APP_SHA"
echo "$SIGN_INFO"
