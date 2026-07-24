# PLAY Session Orchestrator (FEATURE-010)

Camada que organiza a sessão do PLAY: planeja, consulta módulos e mescla
contexto para o Response Builder.

> **Não** responde perguntas · **não** cria informação · somente leitura.
> **Não** altera ERP/agenda/workflow · **não** executa Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/play_orchestrator/`:

PlaySession · PlayIntent · PlayPlan · PlayStep · PlayExecution ·
PlayContext · PlayModuleResult · PlayObservation

## Planner

Tipos: Single Module · Sequential · Parallel · Merged
Nenhum módulo executado duas vezes.

Exemplo — “Posso começar a montagem?”:

1. Lifecycle → 2. Preparation → 3. Daily → 4. Event Brain

## Orchestrator

`LocalPlaySessionOrchestrator` — só consultas aos facades existentes.

## Pipeline

Conversation → Intent → Planner → Orchestrator → Modules →
Merged Context → Response Builder

## UI

Sem nova aba. Painel **Orchestrator Debug** com
`canPlayOrchestratorDebug` (default false; on em `localPlayUi(demoFriendly: true)`).

## Observabilidade

`sessionStarted` · `planBuilt` · `modulesExecuted` · `contextMerged` ·
`sessionCompleted` (facade + PLAY)

## Capability

`canPlayOrchestrator` default **false** · on em `localPlayUi()`
Factory: `localPlayOrchestrator()`

## Testes

- `assistant_play_orchestrator_test.dart` (15)
- `play_orchestrator_widget_test.dart` (15 + 3 cenários)
