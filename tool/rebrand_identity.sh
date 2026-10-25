#!/usr/bin/env bash
# D1.5 — alinhamento de identidade: EventPRO/OPPERAI -> OPPER PRO.
#
# APLICA SOMENTE o que é identidade visível e não tem impacto técnico:
#   1. rótulo do app Android (OPPERAI -> OPPER PRO);
#   2. (o nome no Meta é feito no painel — a API não edita display name).
#
# NÃO toca em: App ID, app secret, tokens, WABA, número comercial, bundle id,
# package Dart, banco, migrations, webhook, callbacks, nem em documentos
# históricos congelados.
#
# DRY-RUN por padrão. Aplique com --apply.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$ROOT/android/app/src/main/AndroidManifest.xml"
APPLY=0
[[ "${1:-}" == "--apply" ]] && APPLY=1

echo "── identidade: EventPRO/OPPERAI → OPPER PRO ──"
echo "raiz: $ROOT"
echo "modo: $([[ $APPLY -eq 1 ]] && echo APLICAR || echo DRY-RUN)"
echo

current="$(grep -oE 'android:label="[^"]*"' "$MANIFEST" | head -1 || true)"
echo "Android android:label atual: ${current:-<ausente>}"

if [[ "$current" == 'android:label="OPPER PRO"' ]]; then
  echo "  já está correto — nada a fazer"
else
  echo "  será alterado para: android:label=\"OPPER PRO\""
  if [[ $APPLY -eq 1 ]]; then
    /usr/bin/sed -i '' 's|android:label="[^"]*"|android:label="OPPER PRO"|' "$MANIFEST"
    echo "  aplicado"
  fi
fi

echo
echo "── verificação de identidade nos manifestos (somente leitura) ──"
for f in \
  "$ROOT/ios/Runner/Info.plist" \
  "$ROOT/macos/Runner/Info.plist" \
  "$ROOT/web/manifest.json" \
  "$ROOT/web/index.html"; do
  [[ -f "$f" ]] || continue
  if grep -qE "OPPER PRO" "$f"; then
    echo "  OK   OPPER PRO  ${f#$ROOT/}"
  else
    echo "  FALTA           ${f#$ROOT/}"
  fi
done

echo
echo "── identificadores técnicos preservados (não alterar) ──"
grep -nE "^name:" "$ROOT/pubspec.yaml" | head -1 | sed 's/^/  /'
grep -nE "PRODUCT_BUNDLE_IDENTIFIER|PRODUCT_NAME" "$ROOT/macos/Runner/Configs/AppInfo.xcconfig" 2>/dev/null | sed 's/^/  /'
grep -nE "applicationId" "$ROOT/android/app/build.gradle"* 2>/dev/null | head -1 | sed 's/^/  /'

echo
echo "── pendente no Meta (manual, painel) ──"
echo "  Configurações → Básico → Nome de exibição: EventPRO → OPPER PRO"
echo "  App não publicado: renomear não dispara App Review."
