# CORREÇÃO CRÍTICA — PDFs EventPRO sem marca "RASCUNHO"

**Data:** 28/08/2026
**Branch:** `recovery/eventpro-congelado-aprovado`
**Status:** **APROVADO pelo PO ✅**

## Problema

O PDF do orçamento em rascunho (`QuoteStatus.draft`) era gerado com uma marca d'água gigante de desenvolvimento ("RASCUNHO") sobre **todas as páginas** do documento, além da coluna "Status: Rascunho" no cabeçalho. O resultado era inaceitável para uso com cliente — o documento parecia um rascunho interno, não uma proposta comercial final.

## Causa raiz

A marca vinha de uma **infraestrutura compartilhada única** (não havia cópia paralela):

1. `lib/features/quotes/pdf/utils/quote_pdf_status_policy.dart` — `draftWatermark = 'RASCUNHO'` e `overlayFor(QuoteStatus.draft)` devolvia `QuotePdfStatusOverlay(watermarkText: 'RASCUNHO')`.
2. `lib/features/quotes/pdf/utils/quote_pdf_document_builder.dart` — todo orçamento recebia `statusOverlay: overlayFor(quote.status)`.
3. `lib/features/quotes/pdf/services/quote_pdf_generator_service.dart` — `_watermarkLayer()` renderizava o texto diagonal gigante em `pw.FullPage` sobre todas as páginas, usando `theme.watermarkTextStyle`.
4. O cabeçalho ainda exibia a coluna "Status: Rascunho" para orçamentos em draft.

**Auditoria dos demais geradores:** Contrato (sem watermark — `contractStatusLabel` não é renderizado), Checklist Operacional (limpo) e Faturamento (não gera PDF). Nenhuma marca DRAFT/DEMO/PREVIEW/TESTE/SAMPLE em nenhum outro gerador.

## Correção aplicada (na origem compartilhada)

- **`quote_pdf_status_policy.dart`**:
  - `overlayFor(QuoteStatus.draft)` → `QuotePdfStatusOverlay()` **vazio** (sem watermark, sem badge).
  - Novo `documentStatusLabel(QuoteStatus.draft)` → `''` (rótulo vazio no documento).
  - Novo `shouldShowStatusColumn(overlay, label)` → `overlay.hasBadge || label.isNotEmpty`.
  - Estados comerciais preservados: `ENVIADO`/`APROVADO` (badge), `RECUSADO`/`CANCELADO` (watermark + badge).
- **`quote_pdf_document_builder.dart`**: `statusLabel` passa a usar `QuotePdfStatusPolicy.documentStatusLabel(quote.status)`.
- **`quote_pdf_generator_service.dart`**: coluna "Status" do cabeçalho (nos 3 templates) só é renderizada quando `shouldShowStatusColumn()` retorna true — no draft, a coluna é omitida.

**Nada de UI, banco, schema, domínio, fluxo de operações, checklist, navegação ou identidade visual foi alterado.**

## Testes

### Atualizados para o novo comportamento

- `test/features/quotes/pdf/quote_pdf_status_policy_test.dart`
- `test/features/quotes/pdf/quote_pdf_generator_acceptance_test.dart`
- `test/features/quotes/pdf/generate_quote_pdf_acceptance_demo_test.dart`
- `test/features/quotes/pdf/quote_pdf_document_builder_test.dart`
- `test/features/quotes/quote_task_020_checkpoint_d_test.dart`

### Novos — proteção contra regressão

- `test/features/quotes/pdf/quote_pdf_no_dev_mark_test.dart`: valida via `extractPdfText` que **nenhum PDF de produção** contém `RASCUNHO`, `DRAFT`, `DEMO`, `PREVIEW`, `TESTE` — cobrindo draft/sent/approved × todos os templates (Básico, Premium, Timbrado, Executive); confirma que o draft mantém conteúdo comercial íntegro e sem coluna de status; confirma que os badges comerciais `ENVIADO`/`APROVADO` permanecem.

### Novos — evidências visuais

- `test/features/quotes/pdf/generate_clean_draft_evidence_test.dart`: gera os 4 templates em draft limpo + Básico enviado + Premium enviado em `build/evidence_pdfs/`.
- `test/features/contracts/pdf/generate_contract_clean_evidence_test.dart`: gera o contrato limpo em `build/evidence_pdfs/`.

## Verificação

| Gate | Resultado |
|------|-----------|
| `flutter analyze` | 0 erros |
| `flutter test test/features/quotes/` | 503 testes |
| `flutter test test/features/contracts/` | 197 testes |
| `flutter test test/features/operations/` | 377 testes |
| `flutter test test/features/quotes/pdf/` | 201 testes |
| `flutter test` (suíte completa) | 4.852 passando (15 falhas = probes `test/.tmp_ref/` pré-existentes) |
| Suíte de produto (sem `.tmp_ref`) | **4.826 passando, 0 falhas** |
| `flutter build macos --debug` | OK |

## Evidências visuais

PDFs reais auditados como **LIMPOS** (sem RASCUNHO/DRAFT/DEMO/PREVIEW/TESTE no texto extraído) em `build/evidence_pdfs/`:

- `orcamento_white_draft.pdf` (Básico, draft)
- `orcamento_darkPremium_draft.pdf` (Premium, draft)
- `orcamento_letterhead_draft.pdf` (Timbrado, draft)
- `orcamento_executive_draft.pdf` (Executive, draft)
- `orcamento_basico_sent.pdf` (Básico, enviado — badge ENVIADO preservado)
- `orcamento_premium_sent.pdf` (Premium, enviado)
- `orcamento_real_po_premium.pdf` (repro do orçamento real FRIGOSUL visto pelo PO, Premium)
- `contrato.pdf` (Contrato)
- `checklist_operacional.pdf` + `checklist_operacional_vazio.pdf` + `checklist_operacional_multipagina.pdf`

Previews da 1ª página em `build/evidence_pdfs/previews/`.

## Confirmação do critério de aceite

- ✅ Nenhum PDF de produção contém "RASCUNHO" ou marca de desenvolvimento.
- ✅ Orçamento em rascunho gera documento FINAL, COMERCIAL e PREMIUM.
- ✅ Logo, cabeçalhos, rodapés, dados do cliente/evento, tabelas, valores, QR codes, assinaturas e informações operacionais inalterados.
- ✅ Estados comerciais preservados.
- ✅ Contrato e Checklist Operacional auditados (já estavam limpos).
