# CHECKPOINT 0.3.9+118 — Recibos do Financeiro

## Objetivo

Entregar a emissão de **recibos de pagamento em PDF** no módulo Financeiro,
com pagamento parcial, segunda via, histórico rastreável e forma de pagamento,
**sem** registrar pagamento fictício, alterar valores ou dar baixa nos
lançamentos financeiros.

**Status:** homologação técnica aprovada; build isolada `0.3.9+118`.
**Branch:** `recovery/eventpro-congelado-aprovado`.

## Decisões do Product Owner incorporadas

| Tema | Decisão | Efeito |
|---|---|---|
| Pagamento parcial | A | Registra o valor recebido; mantém valor total e saldo explícitos, sem quitação |
| Segunda via | A | Mesmo número, rótulo de via, contador e histórico de emissões |
| Experiência de uso | C | Ação no detalhe, histórico em `/financial/receipts` e atalho na tabela |
| Forma de pagamento | A | Capturada na emissão (Pix, dinheiro, cartão, transferência…) |

## Escopo técnico

- **Schema v38 (aditivo):** `financial_receipts`, `financial_receipt_issues`,
  `financial_receipt_number_sequences` + índices únicos (`ensureIndex`).
  Nenhum backfill, nenhuma coluna ou linha existente alterada.
- **Snapshot imutável:** empresa, pagador, serviço, valores e datas são
  congelados no ato da emissão.
- **Numeração:** `REC-AAAA-####`, sequência anual monotônica reservada em
  transação; número nunca é reaproveitado (cancelamento não devolve número).
- **PDF:** 1 página A4, identidade OPPER PRO (dark/gold), logo opcional, valor
  por extenso em pt-BR, aviso "Documento não fiscal".
- **Integrações:** rota `/financial/receipts[/:id]`, header do Financeiro,
  detalhe do lançamento e linhas da tabela.

## Verificações finais de homologação

1. **Migração v38** — `test/homologation/financial_receipt_v38_official_db_test.dart`
   roda sobre uma **cópia** do banco oficial: `user_version` 37 → 38, todas as
   tabelas pré-existentes com a mesma contagem de linhas, tabelas novas vazias,
   `integrity_check = ok`, `foreign_key_check` vazio, reabertura idempotente.
   SHA-256 do banco oficial conferido antes e depois.
2. **Persistência após fechar/reabrir** —
   `integration_test/financial_receipt_persistence_ui_test.dart` roda em
   **processo novo** sobre o mesmo container de homologação: histórico, valores,
   saldo e contador de vias são lidos do banco em disco; a numeração continua em
   `REC-2026-0003`.
3. **Integridade e unicidade da numeração** — auditoria
   `.homolog_evidence/financial_receipts_20261023/10_auditoria_numeracao.txt`:
   `REC-2026-0001..0003`, sequências 1..3, `last_sequence = 3`, nenhum número
   repetido, `integrity_check = ok`.

## Evidências (também em `.homolog_evidence/financial_receipts_20261023/`)

| Arquivo | Conteúdo |
|---|---|
| `recibo_parcial_1via.pdf` / `.png` | REC-2026-0001 · R$ 4.000,00 de R$ 10.000,00 · saldo R$ 6.000,00 |
| `recibo_parcial_2via.pdf` / `.png` | REC-2026-0001 · 2ª via · mesmo número |
| `recibo_integral_1via.pdf` / `.png` | REC-2026-0002 · quitação de R$ 3.000,00 |
| `recibo_apos_reabrir_3.pdf` | REC-2026-0003 · emitido após reabrir o app |
| `01…07_*.png` | Formulário, pré-visualizações e histórico (antes/depois de reabrir) |
| `02_…fase1.log`, `05_…fase2_reabertura.log` | Logs dos testes no app real |
| `10_auditoria_numeracao.txt` | Auditoria do banco do container |
| `00…`, `04_banco_oficial_sha_*.txt` | SHA-256 do banco oficial antes/depois |

## Comandos

```bash
scripts/run_receipt_homolog_ui_test.sh 118
scripts/package_homolog_macos.sh 118 --release recibos
```

Artefato (não promovido): `~/OPPERAI-OFICIAL/HOMOLOGACAO/recibos-0.3.9+118/`.

## Fora de escopo deste checkpoint

- Correções e refinos da Agenda (permanecem fora do commit).
- Promoção da build para oficial, substituição de versões oficiais e qualquer
  escrita no banco oficial.
