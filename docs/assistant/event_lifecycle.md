# Event Lifecycle Copilot (FEATURE-005)

Visão unificada do ciclo de vida do evento no PLAY.

> **NÃO** cria automações · **NÃO** altera ERP · **NÃO** move Workflow.
> **NÃO** cria tarefas/contratos/orçamentos · **NÃO** muda fase automaticamente.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225** (reusa tools operacionais/comerciais).
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/lifecycle/`:

EventLifecycle · EventPhase · EventProgress · EventBlocker · EventDependency ·
EventMilestone · EventNextAction · EventRisk · EventHealth · LifecycleSnapshot ·
LifecycleSummary · LifecycleObservation · LifecycleTimeline

## Fases

LEAD → QUALIFICATION → DISCOVERY → PROPOSAL → NEGOTIATION → CONTRACT →
PLANNING → PRE_SETUP → SETUP → LIVE_EVENT → TEARDOWN → POST_EVENT → CLOSED

Status: NOT_STARTED · IN_PROGRESS · BLOCKED · READY · COMPLETED · CANCELLED

## Engine / Facade

- `LocalLifecycleEngine` — snapshot, summary, progress, health, timeline,
  blockers, dependencies, milestones, nextAction
- `LocalLifecycleFacade` — read-only; consome Proposal / Commercial /
  Operational / Multimodal sem duplicar engines

## Capability

`canEventLifecycle` default **false**
Factories: `localEventLifecycle()` · habilitado em `localPlayUi()`

## Pipeline

“Como está meu evento?”, “Estamos atrasados?”, “Qual o próximo passo?”,
“Existe algum bloqueio?” → Classifier → tool mock → Lifecycle Facade → UI.

## UI

Aba **Lifecycle**: fase, progresso, timeline vertical, saúde, bloqueios,
dependências, marcos, próxima ação.

## Observabilidade

`lifecycleOpened` · `timelineViewed` · `healthViewed` · `blockersViewed` ·
`nextActionViewed` · `summaryGenerated`

## Testes

- `assistant_event_lifecycle_test.dart` (15)
- `play_lifecycle_widget_test.dart` (15 + 3 cenários)
