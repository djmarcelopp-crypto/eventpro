# Executive Timeline (FEATURE-012)

Linha do tempo **executiva somente leitura** do PLAY.

Consolida Lifecycle, Preparation, Daily, Event Brain e Agenda (quando
disponível) em visão cronológica — **sem criar fatos**.

> **Não** altera ERP / agenda / lifecycle / preparation / daily.
> **Não** cria tarefas · **Não** agenda ações · **Não** modifica módulos.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/executive_timeline/`:

ExecutiveTimeline · TimelineSection · TimelineEntry · TimelineMoment ·
TimelineEvent · TimelineSource · TimelineObservation

## Fontes

Somente eco de módulos existentes. Nunca produz informação própria.

## Ordenação

1. Data · 2. Hora · 3. Prioridade · 4. Origem · 5. id
Deduplicação: `origem + timestamp + título`.

## Pipeline

Conversation → Intent → Context Memory → Planner → Orchestrator →
**Executive Timeline** → Response Builder

Executa **somente** quando o Planner inclui `executiveTimeline`
(frases: linha do tempo, timeline, cronologia, sequência…).

## UI

Sem nova aba. Painel **Executive Timeline Debug** com
`canExecutiveTimelineDebug` (default false; on em
`localPlayUi(demoFriendly: true)`).

## Observabilidade

`timelineGenerated` · `timelineSorted` · `timelineMerged` · `timelineViewed`

## Capability

`canExecutiveTimeline` default **false** · on em `localPlayUi()`
Factory: `localExecutiveTimeline()`

## Distinção

Não confundir com Operational Timeline (INT-030) — esta é a visão
**executiva** consolidada do PLAY.

## Testes

- `assistant_executive_timeline_test.dart` (15)
- `play_executive_timeline_widget_test.dart` (15 + 3 cenários)
