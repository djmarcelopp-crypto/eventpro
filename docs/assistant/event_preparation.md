# Event Preparation Copilot (FEATURE-008)

Ready Check do evento no PLAY — visão de prontidão para execução.

> Somente leitura · **não** altera ERP · **não** cria tarefas · **não** envia mensagens.
> **Não** aprova eventos · **não** modifica Workflow/fase · **não** executa Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/event_preparation/`:

PreparationSnapshot · PreparationCategory · PreparationItem · PreparationStatus ·
PreparationIssue · PreparationChecklist · PreparationRecommendation ·
PreparationReadiness · PreparationSummary · PreparationObservation

## Categorias

Local · Energia · Equipe · Equipamentos · Cronograma · Cliente ·
Documentação · Logística · Comunicação

## Status

READY · ATTENTION · BLOCKED · UNKNOWN — sempre com justificativa.

## Engine / Facade

- `LocalPreparationEngine` — readiness 0–100%, checklist, issues, recomendações
- `LocalPreparationFacade` — read-only; pode consultar Lifecycle, Daily Ops,
  Proposal, Operational, Commercial, Workflow, Timeline

## Capability

`canEventPreparation` default **false**
Factories: `localEventPreparation()` · habilitado em `localPlayUi()`

## Pipeline

“Meu evento está pronto?”, “Falta alguma coisa?”, “Posso iniciar a montagem?”,
“Existe algum bloqueio?” → Classifier → tool mock → Preparation Facade → UI.

## UI

Aba **Preparação**: Readiness · Checklist · Categorias · Problemas · Recomendações.

## Observabilidade

`preparationOpened` · `readinessViewed` · `issuesViewed` · `recommendationsViewed`
(integrado no facade e no PLAY)

## Testes

- `assistant_event_preparation_test.dart` (15)
- `play_event_preparation_widget_test.dart` (15 + 3 cenários)
