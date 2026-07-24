# Event Brain — Decision Center (FEATURE-009)

Camada de decisão executiva do PLAY.

> Somente leitura · **não** cria informação nova · **não** altera ERP.
> **Não** cria tarefas · **não** move agenda/workflow · **não** executa Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/event_brain/`:

EventBrainSnapshot · ExecutiveInsight · ExecutivePriority · ExecutiveRisk ·
ExecutiveConflict · ExecutiveOpportunity · ExecutiveRecommendation ·
ExecutiveSummary · ExecutiveObservation

## Fontes (somente leitura)

Operational · Commercial · Proposal · Lifecycle · Daily Operations ·
Event Preparation · Workflow · Timeline · Agenda (quando disponível)

## Engine / Facade

- `LocalEventBrainEngine` — consolida, deduplica, ordena por impacto
- `LocalEventBrainFacade` — orquestra leituras; nunca escreve

## Capability

`canEventBrain` default **false**
Factories: `localEventBrain()` · habilitado em `localPlayUi()`

## Pipeline

“Qual é a situação geral?”, “O que mais preocupa hoje?”,
“Existe alguma inconsistência?”, “Qual decisão devo tomar agora?”
→ Classifier → tool mock → Event Brain → UI

## UI

Aba **Executive**: Resumo · Prioridades · Riscos · Conflitos ·
Oportunidades · Recomendações

## Observabilidade

`executiveOpened` · `summaryViewed` · `prioritiesViewed` · `risksViewed` ·
`conflictsViewed` · `opportunitiesViewed` · `recommendationsViewed`
(integrado no facade e no PLAY)

## Testes

- `assistant_event_brain_test.dart` (15)
- `play_event_brain_widget_test.dart` (15 + 3 cenários)
