#!/usr/bin/env bash
# D2 — instalador OPPER PRO no iPhone do Marcelo.
#
# Pré-requisitos (uma vez):
#   1. iPhone conectado por cabo USB
#   2. Desbloqueado e com "Confiar neste computador" aceito
#   3. iOS 16+: Ajustes → Privacidade e Segurança → Modo de Desenvolvedor → Ativar
#
# Uso:
#   ./scripts/install_iphone.sh              # build + install
#   ./scripts/install_iphone.sh --check      # só diagnostica o dispositivo
#
# Não toca em banco, produção, Mac nem no número comercial.
# Free provisioning: o app expira em 7 dias — basta rodar de novo.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TEAM="URX6AXJ8DP"
BUNDLE_ID="br.com.oppperpro.eventpro"
DEFINES=(
  --dart-define-from-file=env.beta.json
  --dart-define-from-file=env.alibaba.json
  --dart-define-from-file=env.image.json
)

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }

# ─── 1. dispositivo ────────────────────────────────────────────────────────
say "1/4 · Procurando iPhone"

DEVICES_JSON="$(xcrun devicectl list devices 2>/dev/null || true)"
if ! grep -qiE "iphone|ipad" <<<"$DEVICES_JSON"; then
  cat <<'EOF'
  ✗ Nenhum iPhone detectado.

  Confira:
    • cabo USB conectado nas duas pontas (não use hub sem energia)
    • iPhone desbloqueado
    • tocou "Confiar" no alerta do iPhone
    • se não aparecer alerta: desconecte, reconecte e desbloqueie de novo

  Diagnóstico:
    xcrun devicectl list devices
    system_profiler SPUSBDataType | grep -i iphone
EOF
  exit 1
fi

DEVICE_ID="$(grep -iE "iphone|ipad" <<<"$DEVICES_JSON" | head -1 | grep -oE "[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}" || true)"
echo "  ✓ iPhone encontrado${DEVICE_ID:+ ($DEVICE_ID)}"

if [[ "${1:-}" == "--check" ]]; then
  say "Modo --check: nada foi alterado."
  exit 0
fi

# ─── 2. assinatura ─────────────────────────────────────────────────────────
say "2/4 · Verificando assinatura"

if ! security find-identity -v -p codesigning > /tmp/eventpro_codesign_ids.txt 2>/dev/null ||
  ! grep -q "Apple Development" /tmp/eventpro_codesign_ids.txt; then
  echo "  ✗ Certificado 'Apple Development' ausente."
  echo "    Abra o Xcode → Settings → Accounts e faça login com djmarcelopp@gmail.com."
  rm -f /tmp/eventpro_codesign_ids.txt
  exit 1
fi
rm -f /tmp/eventpro_codesign_ids.txt
echo "  ✓ Certificado Apple Development presente"
echo "  ✓ Time: $TEAM · Bundle: $BUNDLE_ID"

# ─── 3. build ──────────────────────────────────────────────────────────────
say "3/4 · Compilando (release, assinado)"

# GUARDA DE CREDENCIAIS — antes do build.
#
# O DJ PRO AI só fala com o modelo quando `DJPROAI_ENDPOINT`/`DJPROAI_SECRET`
# entram no binário. Sem os arquivos, `flutter build` FALHA — e a versão
# anterior deste script engolia a falha (`|| true`) e compilava mesmo assim:
# o app abria com o reasoner determinístico, sem tool calling, e o DJ PRO AI
# parecia ter "regredido". Um build sem cérebro não pode ser instalado em
# silêncio.
for f in "${DEFINES[@]}"; do
  file="${f#--dart-define-from-file=}"
  [[ -f "$file" ]] || {
    echo "  ✗ $file não existe nesta árvore."
    echo "    Copie de ~/eventpro/ (é gitignored, nunca versionado) e rode de novo."
    exit 1
  }
done
echo "  ✓ defines de IA presentes"

# Gera o snapshot Dart com os defines de produção.
# flutter build é usado apenas para compilar o bundle; a assinatura é feita
# pelo xcodebuild abaixo — flutter NÃO passa -allowProvisioningUpdates, e sem
# essa flag o Xcode nunca registra o device nem emite o profile.
flutter build ios --release "${DEFINES[@]}" --build-number "$(date +%y%m%d%H%M)" --no-codesign >/dev/null

DEST="platform=iOS,id=$DEVICE_ID"

# O DerivedData é indexado pelo caminho do workspace: cada worktree gera um
# hash diferente. Fixar o hash (como antes) fazia o build passar e o script
# falhar em "Build não gerou ... Runner.app". Resolve o diretório real.
DERIVED="$(xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner \
  -configuration Release -sdk iphoneos -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/^ *TARGET_BUILD_DIR = /{print $2; exit}')"
if [[ -z "${DERIVED:-}" ]]; then
  DERIVED="$HOME/Library/Developer/Xcode/DerivedData/Runner-cyifmuwiqfofapeoybwgbbkfmvef/Build/Products/Release-iphoneos"
fi

# O pipe com `tail` devolveria o status do tail e esconderia a falha do build.
# Aqui o status real é capturado e o destino indisponível é reportado.
set +e
BUILD_LOG="$(mktemp)"
xcodebuild -workspace ios/Runner.xcworkspace \
  -scheme Runner -configuration Release -sdk iphoneos \
  -destination "$DEST" \
  -allowProvisioningUpdates \
  build >"$BUILD_LOG" 2>&1
BUILD_STATUS=$?
set -e
tail -3 "$BUILD_LOG" | sed 's/^/  /'

if [[ $BUILD_STATUS -ne 0 ]]; then
  if grep -qiE "Unable to find a destination|not available|unavailable" "$BUILD_LOG"; then
    cat <<'EOF'

  ✗ O iPhone está pareado, mas indisponível para build.

  Isso acontece quando a tela está BLOQUEADA ou o aparelho está dormindo.
    1. Desbloqueie o iPhone e deixe na tela inicial
    2. Se aparecer "Confiar neste computador", toque em Confiar
    3. Rode este script novamente

  Conferir o estado:
    xcrun devicectl list devices
EOF
  else
    echo "  ✗ Build falhou (status $BUILD_STATUS). Log completo: $BUILD_LOG"
    exit 1
  fi
  exit 1
fi
rm -f "$BUILD_LOG"

APP="$DERIVED/Runner.app"
[[ -d "$APP" ]] || {
  echo "  ✗ Build não gerou $APP"
  echo "    DerivedData resolvido: $DERIVED"
  exit 1
}

# GUARDA DE CREDENCIAIS — depois do build: o host do endpoint tem de estar
# DENTRO do binário. É a prova de que o Agent Core vai acordar com tool calling
# (o `String.fromEnvironment` só existe se o define foi compilado).
ENDPOINT_HOST="$(python3 -c "
import json,urllib.parse
print(urllib.parse.urlparse(json.load(open('env.beta.json'))['DJPROAI_ENDPOINT']).netloc)
")"
# `strings | grep -q` sob `pipefail` dá falso negativo: o grep sai no primeiro
# casamento, o strings recebe SIGPIPE (141) e o pipe inteiro "falha" — foi o que
# reprovou um build com a IA embutida. Lê o dump inteiro primeiro.
BINARY_STRINGS="$(mktemp)"
strings "$APP/Frameworks/App.framework/App" >"$BINARY_STRINGS"
if ! grep -q "$ENDPOINT_HOST" "$BINARY_STRINGS"; then
  rm -f "$BINARY_STRINGS"
  echo "  ✗ O binário NÃO contém $ENDPOINT_HOST — este build ficaria sem IA."
  exit 1
fi
rm -f "$BINARY_STRINGS"
echo "  ✓ endpoint de IA presente no binário"

echo "  ✓ $APP"
/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist" 2>/dev/null | sed 's/^/    bundle: /'
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Info.plist" 2>/dev/null | sed 's/^/    versão: /'

# ─── 4. instalação ─────────────────────────────────────────────────────────
say "4/4 · Instalando no iPhone"

if [[ -n "$DEVICE_ID" ]]; then
  xcrun devicectl device install app --device "$DEVICE_ID" "$APP" 2>&1 | sed 's/^/  /'
else
  flutter install --release -d "$(flutter devices 2>/dev/null | grep -iE "iphone|ipad" | head -1 | awk '{print $NF}')"
fi

cat <<EOF

  ✓ OPPER PRO instalado.

  No iPhone:
    • o ícone pode pedir confiança: Ajustes → Geral → VPN e Gerenciamento
      de Dispositivos → Apple Development: djmarcelopp@gmail.com → Confiar
    • abra o app e valide: abertura, módulos, Agenda, Catálogo, Orçamentos

  Validade do free provisioning: 7 dias.
  Para renovar, rode este script novamente.
EOF
