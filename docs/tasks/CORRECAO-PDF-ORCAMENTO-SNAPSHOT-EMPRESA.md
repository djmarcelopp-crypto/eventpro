# CORREÇÃO — PDF do orçamento bloqueado ("dados congelados da empresa emissora")

**Data:** 09/10/2026
**Módulo:** Orçamentos / PDF
**Status:** corrigido e validado na prévia isolada (sem commit)

## Sintoma

No orçamento `ORC-2026-0002`, os botões **Visualizar PDF** e **Salvar PDF**
ficavam desabilitados com o aviso:

> Este orçamento não possui os dados congelados da empresa emissora.

## Investigação (fluxo completo)

O PDF de orçamento só é elegível quando `Quote.companySnapshot != null`
(`QuotePdfEligibility`). O snapshot é montado no save do orçamento a partir de
`companyProfileProvider`:

`new_quote_screen._save` → `QuoteNewDraftCompanySnapshotCoordinator.build`
→ `QuoteCompanySnapshotBuilder.fromProfile` → `Quote.companySnapshot`
→ `QuoteDraftCreationService` → `QuotesDao.insertQuoteGraph`
(`quote_company_snapshots`).

Se `companyProfileProvider` for `null`, o snapshot é `null` e o PDF permanece
bloqueado — comportamento **intencional** para orçamentos legados
(`docs/business-rules/pdf.md`).

## Causa raiz

Duas falhas no **ambiente demonstrativo** (ambiente onde o bloqueio foi visto):

1. O `DemoSeeder` **nunca criava um perfil de empresa** e inseria os orçamentos
   demo (`demo-quote-today` / `demo-quote-week`) **sem** `companySnapshot`.
   Como o banco demo não tinha `company_profile` nem `quote_company_snapshots`,
   todo orçamento demo nascia inelegível para PDF.
2. `DemoEnvironmentNotifier._refreshModuleState()` recarregava clientes e
   orçamentos, mas **não reidratava `companyProfileProvider`**. Mesmo que um
   perfil passasse a existir no banco, o provider em memória continuava `null`
   até reiniciar o app — novos orçamentos nasceriam sem snapshot.

O fluxo de criação real (`new_quote_screen` com empresa configurada) já estava
correto e coberto por testes (`quote_task_019_checkpoint_c_test`).

## Correção

- `lib/features/demo/utils/demo_seeder.dart`
  - Cria um **perfil de empresa demo** completo quando não existe perfil
    (claramente fictício: "Empresa Demonstração"). Se já existir um perfil real,
    **reaproveita-o** e nunca o sobrescreve.
  - Passa `companySnapshot` (via `QuoteCompanySnapshotBuilder.fromProfile`) para
    os orçamentos demo.
- `lib/features/demo/providers/demo_environment_provider.dart`
  - Injeta `companyProfileRepositoryProvider` no seeder.
  - Reidrata `companyProfileProvider` após carregar/limpar o ambiente demo.
- `lib/features/demo/models/demo_seed_manifest.dart`
  - Novo campo `companyProfileSeeded` (persistido) para o `clear()` saber se o
    perfil foi criado pelo próprio seeder.
- `lib/core/database/daos/company_profiles_dao.dart`
  - `deleteSingleton()` — usado **apenas** pelo seeder para desfazer o perfil que
    ele mesmo criou. Nunca toca perfil real do usuário.

Orçamentos legados sem snapshot **continuam bloqueados com o aviso**: não há
backfill silencioso nem atribuição dos dados atuais como se fossem históricos.
A recuperação segura disponível é o reload explícito do ambiente demo, que
recria os orçamentos com o snapshot correto e o timestamp de captura real.

## Testes

- `test/features/demo/utils/demo_seeder_test.dart` (18 testes):
  - demo cria perfil + todos os orçamentos demo com snapshot;
  - perfil real existente é reutilizado e **não** é apagado no clear;
  - clear remove o perfil demo criado pelo seeder;
  - **gera PDF real** de cada orçamento demo (assinatura `%PDF`, arquivo > 1 KB,
    texto extraído contém a empresa emissora) em `build/evidence_pdfs/demo_snapshot/`;
  - orçamento legado sem snapshot continua bloqueado com a mensagem padrão.

## Verificação

| Gate | Resultado |
|------|-----------|
| `flutter analyze` | 0 erros (mesmos infos/warnings pré-existentes) |
| `flutter test test/features/demo/` | 18/18 |
| `flutter test quotes + contracts + operations + settings` | 1732/1732 |
| Suíte completa | ver handoff |

## Evidência real (prévia isolada, bundle `com.example.eventpro.opperproprevia`)

- Recarregar ambiente demo cria `company_profile` (1) e `quote_company_snapshots` (2).
- Orçamento demo abre com **Visualizar PDF** e **Salvar PDF** habilitados, sem aviso.
- Preview do PDF exibe "Empresa Demonstração".
- PDF **salvo pelo app** (3 páginas, 36 KB, `%PDF-1.5`) em
  `~/Desktop/OPPER_PRO-PREVIA-MASTER/evidencia/PDF-ORC-2026-0003-salvo-pelo-app.pdf`,
  com a empresa emissora presente no texto.
