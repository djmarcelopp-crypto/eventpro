# FATURAMENTO → FINANCEIRO — Receita automática ao pagar Invoice

**Data:** 03/09/2026
**Branch:** `recovery/eventpro-congelado-aprovado`
**Status:** **APROVADO e HOMOLOGADO no Beta (banco real + app real + Mac) ✅** — 03/09/2026.

**Homologação real (schema v31):** migração v30 → v31 executada pelo app no banco real do Beta (`user_version 30 → 31`, `integrity_check: ok`, dados históricos preservados — ORC-2026-0006, INV-2026-0002, INV-2026-0004 e lançamento de R$ 3.000 intactos, sem receita automática retroativa). Teste funcional real no fluxo da UI (Invoice nova → Registrar pagamento → receita automática no Financeiro) **aprovado no Beta**.

## Objetivo

Integrar automaticamente Billing/Faturamento ao Financeiro. A auditoria confirmou que, até o schema v30, marcar uma Invoice como `paid` apenas atualizava `invoices.status` + `paidAt` — **não** criava lançamento no Financeiro. Esta etapa implementa a integração automática:

```text
INVOICE
↓
REGISTRAR PAGAMENTO
↓
PAID
↓
CRIAR AUTOMATICAMENTE UMA RECEITA
↓
FINANCEIRO
```

## Regras registradas (decisões do PO)

1. **A partir do schema v31**, marcar uma Invoice como `paid` gera automaticamente uma receita (income) no Financeiro.
2. A receita fica vinculada diretamente à **`invoiceId`** (fatura específica) e também ao **`quoteId`** (agregação por orçamento, preservada). Não se usa apenas `quoteId` porque um orçamento pode ter várias invoices/parcelas/receitas manuais.
3. **1 Invoice paga = 1 receita financeira automática** — nunca duplicar, mesmo se a operação for repetida.
4. **Não existe backfill** para invoices/pagamentos históricos: nada é vinculado retroativamente, nada é apagado, nada é duplicado. O histórico existente permanece intocado (`invoice_id = NULL`).
5. A **categoria automática** segue a regra aprovada **`single_active`**: a receita usa a **única** categoria de receita ativa; se não houver exatamente uma, o pagamento é **bloqueado** (`validationFailed`) com mensagem orientativa para configurar a categoria — a categoria nunca é adivinhada.
6. A **data de competência** do lançamento é a **data do pagamento** (igual ao lançamento manual pago).
7. A operação é **atômica** (transação única): nunca há Invoice `paid` sem receita, nem receita sem pagamento correspondente persistido.

## Schema (v30 → v31)

- `financial_entries.invoice_id TEXT NULL` — coluna **nullable** com FK → `invoices(id)` `ON DELETE SET NULL` (lançamentos manuais seguem sem fatura).
- Índice **único** `idx_financial_entries_invoice_id` — no SQLite, múltiplos `NULL` são permitidos, portanto lançamentos manuais ficam livres, mas **1 fatura ⇒ no máx. 1 receita** é garantido no banco.
- Migration idempotente seguindo o padrão do projeto (`ensureColumn` + `PRAGMA table_info`), com guarda de existência da tabela `financial_entries` (bancos legados "subset" de testes não são quebrados).
- `schemaVersion` 30 → **31**.

## Arquitetura

- **`InvoicePaidRevenueService`** (novo, em Billing): orquestra a integração. Dentro de `AppDatabase.transaction`:
  1. relê a fatura por id;
  2. valida a transição `issued → paid` via `InvoiceStatusTransitions.canTransition` (faturas já pagas/legado → `invalidTransition`, sem receita retroativa);
  3. guarda de idempotência: `findByInvoiceId` — se já existe receita da fatura, não insere;
  4. resolve a categoria `single_active` (senão `validationFailed` bloqueando o pagamento);
  5. monta a `FinancialEntry` (income, `amountCents = invoice.totalCents`, descrição `Fatura <número>`, `paid`, `quoteId` + `invoiceId`);
  6. grava via `FinancialEntryService.create` + `InvoiceRepository.update` na **mesma transação**.
- **`InvoiceWorkflowService`**: recebe `paidRevenueService` opcional. No `advance(…, paid)` delega ao orquestrador quando presente; sem ele (testes legados), mantém o `InvoiceService.markPaid` puro original — nenhuma regressão.
- **`InvoiceNotifier.markPaid`**: após sucesso, **invalida `financialEntriesProvider`** para o Financeiro refletir a nova receita imediatamente.
- `FinancialEntry` ganha `invoiceId` (model + mapper + DAO `getByInvoiceId` + repositório `findByInvoiceId`). O vínculo `quoteId` é mantido.

## Arquivos

**Novos**
- `lib/features/billing/utils/invoice_paid_revenue_service.dart`
- `lib/features/billing/providers/invoice_paid_revenue_service_provider.dart`
- `test/features/billing/utils/invoice_paid_revenue_service_test.dart`
- `test/core/database/financial_entry_invoice_link_migration_test.dart`

**Alterados**
- `lib/core/database/tables.dart` — coluna `invoice_id` + índice único.
- `lib/core/database/app_database.dart` — `schemaVersion 31` + migração v31 (com guarda de existência da tabela).
- `lib/core/database/app_database.g.dart` — regenerado (`build_runner`).
- `lib/core/database/daos/financial_entries_dao.dart` — `getByInvoiceId`.
- `lib/features/financial/models/financial_entry.dart` — `invoiceId` + `clearInvoiceId`.
- `lib/features/financial/data/mappers/financial_entry_mapper.dart` — mapeia `invoiceId`.
- `lib/features/financial/data/repositories/financial_entry_repository.dart` + `drift_financial_entry_repository.dart` — `findByInvoiceId`.
- `lib/features/billing/utils/invoice_workflow_service.dart` — delega `paid` ao orquestrador (opcional).
- `lib/features/billing/providers/invoice_workflow_service_provider.dart` — injeta o orquestrador.
- `lib/features/billing/providers/invoice_provider.dart` — invalida o Financeiro pós-pagamento.
- Testes: fakes (`fake_financial_entry_repository`, `billing_repository_test_overrides`) e 31 arquivos de teste com `schemaVersion`/`user_version` 30 → 31.

## Testes

- Orquestrador (`invoice_paid_revenue_service_test.dart`): sucesso (valor/categoria/vínculos/data), idempotência (repetição não duplica), bloqueio sem categoria única ativa, fatura inexistente, fatura legada já paga sem receita retroativa, e **rollback atômico** quando a gravação da fatura falha.
- Migração v30→v31 (`financial_entry_invoice_link_migration_test.dart`): coluna adicionada preservando dados (histórico com `invoice_id = NULL`), índice único criado, duplicidade da mesma fatura rejeitada no banco, lançamentos manuais livres.
- Regressão: `flutter test test/features/billing test/features/financial` (228) e `test/core/database` (62) verdes; suíte de produto **5.015 testes passando** (17 falhas apenas em probes temporários `test/.tmp_ref`, ignorados no git).

## Gates

| Gate | Resultado |
|---|---|
| `dart format` | OK |
| `flutter analyze` | 0 erros (infos/warnings pré-existentes da baseline) |
| `flutter test test/features/billing test/features/financial` | 228/228 |
| `flutter test test/core/database` | 62/62 |
| `flutter test` (suíte completa) | 5.015 passando; 17 falhas em `test/.tmp_ref` (probes ignorados — baseline) |
| `flutter build macos --debug` | ✅ |

## Observações

- O banco real do PO migra de `user_version 30` → `31` na primeira abertura com esta versão; dados existentes (ex.: receita manual de R$ 3.000 e `INV-2026-0004`) permanecem intactos, sem vínculo retroativo.
- No banco real existe exatamente uma categoria de receita ativa (`Entrada Contratual`), portanto o fluxo automático funciona sem bloqueio.
- Nenhum bump de versão do aplicativo; nenhuma alteração fora do escopo desta etapa.
