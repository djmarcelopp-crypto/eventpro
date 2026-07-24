# PLAY Response Builder (FEATURE-014)

Camada **determinística de composição** de resposta executiva do PLAY.

Converte o contexto consolidado (Context Memory / Orchestrator / Timeline /
Cross Module Insights) em um `PlayResponseBlueprint` imutável e rastreável —
**sem** gerar texto por IA e **sem** efeitos colaterais.

> **Não** é módulo do Planner (`PlayModuleId`).
> **Não** altera `LocalAssistantResponseBuilder.build()` nem `AssistantResponse`.
> **Não** cria actions / suggestions / fatos.
> **Não** altera ERP / agenda / Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/play_response_builder/`

IDs usam `playResponseStableDigest` (SHA-256 hex prefix via `package:crypto`) —
**sem** `String.hashCode` e **sem** conteúdo bruto/PII no ID.

## Resultado tipado

| Status | Engine | Blueprint | Apresentação PLAY |
|--------|--------|-----------|-------------------|
| `composed` | sim | válido | legado essencial + seções não duplicadas |
| `capabilityDisabled` | não | ausente | legado |
| `insufficientContext` | sim | válido + limitações | legado (se houver) + limitações na reply |
| `internalFallback` | falhou | ausente | legado + `compositionFallbacks` |

## Limitações parciais

`timeline_unavailable` / `insights_unavailable` **somente** quando a fonte
consta em `planModuleIds` e **não** foi entregue. Fonte não planejada → sem
limitação correspondente.

## PlayContext (sem ID canônico)

- `originId` vazio; dedupe por `originType|text:normalized`
- `originType` inclui categoria (`playContext.summary`, `playContext.risk`, …)
- mesmo texto em categorias distintas → **dois itens** (documentado)
- texto repetido na mesma categoria → **um item**

## Ordenação

1. prioridade/severidade (`sortRank`)
2. relevância determinística (token overlap intent/plano/texto)
3. recência (`recencyAt` do momento da Timeline — nunca wall-clock)
4. ID estável

A relevância **não inventa** fatos; apenas ordena itens já selecionados.

## Imutabilidade

Factories + listas `List.unmodifiable` em Blueprint / Section / Item /
CompositionInput (`planModuleIds`).

## Debug vs métricas

- `PlayResponseBuilderTurnMetrics` — sanitizado; sempre no pipeline
- `PlayResponseBuilderDebugViewModel` — conteúdo interno **somente** com
  `canPlayResponseBuilderDebug`

## Capability

`canPlayResponseBuilder` default **false** · on em `localPlayUi()`
`canPlayResponseBuilderDebug` default **false** · on em `demoFriendly`
Factory: `localPlayResponseBuilder()` (caps off)

## Testes

- `assistant_play_response_builder_test.dart` (35)
- `play_response_builder_widget_test.dart` (12)
