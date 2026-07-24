# Cross Module Insights (FEATURE-013)

Camada de **correlação somente leitura** entre módulos do PLAY.

Identifica relações entre snapshots já existentes e produz insights
executivos — **sem criar fatos**.

> **Não** altera ERP / agenda / lifecycle / proposal / commercial.
> **Não** cria tarefas · **Não** executa Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/cross_module_insights/`:

CrossModuleInsights · InsightGroup · CrossModuleInsight · InsightEvidence ·
InsightRelationship · InsightSeverity · InsightSource · InsightObservation

## Fontes

Lifecycle · Preparation · Daily · Event Brain · Commercial · Proposal ·
Operational · Executive Timeline · Context Memory

Nunca consulta banco diretamente.

## Pipeline

… → Planner → Orchestrator → Executive Timeline → **Cross Module Insights**
→ PLAY Response Builder (FEATURE-014, post-process) → Evidence Explorer (FEATURE-015, post-process) → Decision Brief (FEATURE-016, post-process) → apresentação PLAY

Executa **somente** quando o Planner inclui `crossModuleInsights`.

## UI

Sem nova aba. Painel **Cross Module Insights Debug** com
`canCrossModuleInsightsDebug` (default false; on em
`localPlayUi(demoFriendly: true)`).

## Observabilidade

`insightsGenerated` · `insightsGrouped` · `insightsRanked` · `insightsViewed`

## Capability

`canCrossModuleInsights` default **false** · on em `localPlayUi()`
Factory: `localCrossModuleInsights()`

## Testes

- `assistant_cross_module_insights_test.dart` (15)
- `play_cross_module_insights_widget_test.dart` (15 + 3 cenários)
