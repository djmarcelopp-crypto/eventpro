# Daily Operations Copilot (FEATURE-006)

Painel operacional diário do PLAY (“Hoje”).

> Somente leitura · **não** altera ERP · **não** cria tarefas · **não** envia mensagens.
> **Não** cria contratos/orçamentos · **não** executa Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/daily_operations/`:

`DailyOperationSnapshot` · prioridades · alertas · eventos · próximos passos ·
resumo executivo · observabilidade

## Prioridades

CRITICAL · HIGH · MEDIUM · LOW — sempre com justificativa.

## Engine / Facade

- `LocalDailyOperationsEngine`
- `LocalDailyOperationsFacade` (pode ler Lifecycle/Proposal; nunca escreve)

## Capability

`canDailyOperations` default **false**
Factories: `localDailyOperations()` · habilitado em `localPlayUi()`

## Pipeline

“Como está meu dia?”, “O que precisa da minha atenção?”, “Qual evento é prioridade?”
→ Classifier → tool mock → Daily Facade → UI.

## UI

Aba **Hoje**: Resumo Executivo · Prioridades · Eventos · Alertas · Próximas ações.

## Observabilidade

`dailyOpened` · `dailySummaryViewed` · `alertsViewed` · `prioritiesViewed`

## Testes

- `assistant_daily_operations_test.dart` (15)
- `play_daily_operations_widget_test.dart` (15 + 3 cenários)
