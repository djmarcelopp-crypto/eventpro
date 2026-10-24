#!/usr/bin/env bash
# Homologação ISOLADA dos recibos do Financeiro (bundle com.example.eventpro.homolog118).
#
# FASE 1 (processo novo): semeia o container com uma CÓPIA do banco ativo, emite
#   recibo parcial, 2ª via e recibo integral pelo app real.
# FASE 2 (OUTRO processo novo, sem semear): reabre o app, confere o histórico
#   persistido, emite mais um recibo (numeração continua) e uma 2ª via.
# FECHAMENTO: exporta banco, PDFs e capturas; audita a numeração; confere que o
#   banco oficial continua com o MESMO SHA-256.
#
# O banco oficial NUNCA é aberto por este processo: o app usa o bundle id de
# homologação, que enxerga apenas o container homônimo.
set -euo pipefail
cd "$(dirname "$0")/.."

BUILD="${1:-118}"
OFFICIAL_DB="$HOME/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite"
CONTAINER="$HOME/Library/Containers/com.example.eventpro.homolog$BUILD"
CONTAINER_DB="$CONTAINER/Data/Library/Application Support/com.example.eventpro.homolog$BUILD/eventpro/db/eventpro.sqlite"
EVIDENCE=".homolog_evidence/financial_receipts_20261023"
APPINFO="macos/Runner/Configs/AppInfo.xcconfig"

if [[ ! -f "$OFFICIAL_DB" ]]; then
  echo "ERRO: banco oficial não encontrado em $OFFICIAL_DB" >&2
  exit 1
fi

mkdir -p "$EVIDENCE"
OFFICIAL_SHA_BEFORE=$(shasum -a 256 "$OFFICIAL_DB" | awk '{print $1}')
echo "SHA-256 do banco oficial (antes): $OFFICIAL_SHA_BEFORE" | tee "$EVIDENCE/00_banco_oficial_sha_antes.txt"

# Seed: cópia do banco ativo para o container isolado (v37 -> v38 na abertura).
mkdir -p "$(dirname "$CONTAINER_DB")"
if [[ -f "$CONTAINER_DB" ]]; then
  cp "$CONTAINER_DB" "$EVIDENCE/homolog${BUILD}_db_anterior.sqlite"
fi
cp "$OFFICIAL_DB" "$CONTAINER_DB"
echo "Seed do container homolog$BUILD: $(shasum -a 256 "$CONTAINER_DB" | awk '{print $1}')" | tee "$EVIDENCE/01_seed_homolog.txt"
rm -rf "$CONTAINER/Data/Library/Application Support/com.example.eventpro.homolog$BUILD/recibos_evidencia"
rm -f "$EVIDENCE"/0[1-7]_*.png "$EVIDENCE"/recibo_*.pdf "$EVIDENCE"/recibo_*.png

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

sed -i '' "s/^PRODUCT_NAME = .*/PRODUCT_NAME = OPPER PRO HOMOLOG $BUILD/" "$APPINFO"
sed -i '' "s/^PRODUCT_BUNDLE_IDENTIFIER = .*/PRODUCT_BUNDLE_IDENTIFIER = com.example.eventpro.homolog$BUILD/" "$APPINFO"

# FASE 1 — emissão.
set +e
flutter test integration_test/financial_receipt_ui_test.dart \
  -d macos \
  --dart-define-from-file=env.beta.json \
  -r expanded 2>&1 | tee "$EVIDENCE/02_integration_test_fase1.log"
STATUS1=${PIPESTATUS[0]}
set -e

# FASE 2 — reabertura em processo NOVO, mesmo container, sem semear de novo.
STATUS2=1
if [[ "$STATUS1" -eq 0 ]]; then
  set +e
  flutter test integration_test/financial_receipt_persistence_ui_test.dart \
    -d macos \
    --dart-define-from-file=env.beta.json \
    -r expanded 2>&1 | tee "$EVIDENCE/05_integration_test_fase2_reabertura.log"
  STATUS2=${PIPESTATUS[0]}
  set -e
fi

# Exporta o banco de homologação (com os recibos gravados) e os artefatos.
if [[ -f "$CONTAINER_DB" ]]; then
  cp "$CONTAINER_DB" "$EVIDENCE/03_homolog${BUILD}_apos_testes.sqlite"
fi
PDFS="$CONTAINER/Data/Library/Application Support/com.example.eventpro.homolog$BUILD/recibos_evidencia"
if [[ -d "$PDFS" ]]; then
  cp "$PDFS"/*.pdf "$PDFS"/*.png "$EVIDENCE"/ 2>/dev/null || true
fi

# AUDITORIA DA NUMERAÇÃO (somente leitura sobre a CÓPIA do container).
if [[ -f "$EVIDENCE/03_homolog${BUILD}_apos_testes.sqlite" ]]; then
  DB="$EVIDENCE/03_homolog${BUILD}_apos_testes.sqlite"
  {
    echo "== versão do schema =="
    sqlite3 "$DB" "PRAGMA user_version;"
    echo
    echo "== recibos (número, sequência, vias, recebido, total, saldo) =="
    sqlite3 -header -column "$DB" \
      "SELECT number, sequence, copy_count, received_amount_cents,
              entry_amount_cents, remaining_amount_cents
         FROM financial_receipts ORDER BY year, sequence;"
    echo
    echo "== histórico de vias =="
    sqlite3 -header -column "$DB" \
      "SELECT r.number, i.copy_number FROM financial_receipt_issues i
         JOIN financial_receipts r ON r.id = i.receipt_id
        ORDER BY r.number, i.copy_number;"
    echo
    echo "== sequência anual =="
    sqlite3 -header -column "$DB" \
      "SELECT year, last_sequence FROM financial_receipt_number_sequences;"
    echo
    echo "== índices únicos =="
    sqlite3 "$DB" \
      "SELECT name FROM sqlite_master WHERE type = 'index'
        AND tbl_name LIKE 'financial_receipt%' ORDER BY name;"
    echo
    echo "== números repetidos (esperado: vazio) =="
    sqlite3 "$DB" \
      "SELECT number FROM financial_receipts GROUP BY number HAVING COUNT(*) > 1;"
    echo
    echo "== integridade =="
    sqlite3 "$DB" "PRAGMA integrity_check;"
    echo "-- foreign_key_check (esperado: vazio) --"
    sqlite3 "$DB" "PRAGMA foreign_key_check;"
  } > "$EVIDENCE/10_auditoria_numeracao.txt" 2>&1
fi

OFFICIAL_SHA_AFTER=$(shasum -a 256 "$OFFICIAL_DB" | awk '{print $1}')
{
  echo "SHA-256 do banco oficial (depois): $OFFICIAL_SHA_AFTER"
  if [[ "$OFFICIAL_SHA_AFTER" == "$OFFICIAL_SHA_BEFORE" ]]; then
    echo "RESULTADO: banco oficial INTACTO."
  else
    echo "RESULTADO: ALERTA — o hash do banco oficial mudou."
  fi
} | tee "$EVIDENCE/04_banco_oficial_sha_depois.txt"

if [[ "$STATUS1" -ne 0 ]]; then
  exit "$STATUS1"
fi
exit "$STATUS2"
