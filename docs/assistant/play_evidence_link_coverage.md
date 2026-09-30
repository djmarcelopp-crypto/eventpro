# PLAY Evidence Link Coverage (FEATURE-019)

Camada **somente leitura** pós–Evidence Explorer (FEATURE-015).

Projeta `AssistantToolResult.references` (`toolRes.result.references`) em
`PlayEvidenceLinkCoverage` — links seguros por mensagem PLAY — **sem** criar
evidências, **sem** alterar reply/blueprint/bundle 015/brief 016/follow-ups 017/
continuidade 018.

> **Não** é módulo do Planner (`PlayModuleId`).
> Sem HTTP / SDK / IA externa / migrations / writes / safe actions.
> Catálogo permanece **225**.
> `schemaVersion` **35** (inclui a coluna `scope` da Agenda, v29; a tabela
> `invoice_number_sequences` de números monotônicos de faturas, v30; a receita
> automática do Faturamento → Financeiro, v31; o estorno de fatura paga, v32;
> os dados do evento com snapshot no contrato, v33; a data final do evento
> multi-dia + as garantias por orçamento, v34; e a data final do evento no lote
> operacional, v35).

## Fluxo

```
… → Tools(mock) → toolRes
  → PLAY Response Builder (FEATURE-014)
  → Evidence Explorer (FEATURE-015, 1×)
  → Evidence Link Coverage (FEATURE-019, 1×; fora do Planner)
  → Decision Brief (FEATURE-016; input = só 015)
  → Guided Follow-ups (FEATURE-017)
  → Follow-up Continuity (FEATURE-018)
  → apresentação PLAY
```

## Domínio

`lib/features/assistant/domain/play_evidence_link_coverage/`

- `PlayEvidenceSourceLink` (`pels|<hex16>`)
- `PlayEvidenceLinkAssociation` (`exactEvidenceMatch` | `consultedSource`)
  + `List<String> evidenceItemIds` (ordenados, únicos, imutáveis; via `bundle.allItems`)
- `PlayEvidenceLinkCoverage` (`pelc|<hex16>` — material inclui sourceLinkId,
  associationKind e evidenceItemIds)
- Engine determinística + facade capability-gated
- Digest: namespace sobre `playResponseStableDigest` (FEATURE-014)

**Proibido no domínio:** Flutter, GoRouter, `AppRoutes`, `presentation/*`,
leitura de `data`/`message`/`rawText`.

## Aliases

`client`/`customer` → `client` · `quote` · `agendaBlock`/`schedule` → `agendaBlock` ·
`equipment` · `contract` · `invoice`

Rejeita: `event`, `budget`, kind null, ID inválido. `reference.key` nunca define kind.

## Pré-requisitos 015

- `evidenceResult == null` → só `consultedSource`
- `available`/`partial` com `bundle == null` → `prerequisitesUnavailable`
- bundle com `messageId` divergente → `prerequisitesUnavailable`
- conflito bilateral de `correlationId` → `prerequisitesUnavailable`
- `capabilityDisabled`/`noEvidence`/`internalFallback` sem bundle → só consulted
- exact somente com `available`/`partial` + bundle alinhado

## Contadores

- `seen` = referências brutas
- `accepted` = válidas antes do dedupe
- `rejected` = inválidas
- `duplicatesCollapsed` = válidas colapsadas
- status `available`/`partial` considera `rejected` antes do dedupe

**Interação (controller):** `linkCoveragePanelsViewed` (idempotente por `messageId`);
`linkCoverageSourcesOpened` (idempotente por `(messageId, sourceLinkId)` — conta
somente no `onPressed` de “Abrir origem”; expand/rebuild não incrementam).

## Capabilities

- `canPlayEvidenceLinkCoverage` / `canPlayEvidenceLinkCoverageDebug` (default `false`)
- `localPlayUi()`: principal on; debug só `demoFriendly: true`
- Factory: `localPlayEvidenceLinkCoverage()` (cap permanece false)

## UI

Chip **“Fontes consultadas (N)”** na mensagem PLAY do turno.
Badges: `Ligada à evidência` / `Fonte consultada` (sem claim).
Navegação via `PlayEvidenceRouteResolver` (015).

## Testes

- `assistant_play_evidence_link_coverage_test.dart`
- `play_evidence_link_coverage_widget_test.dart`

## Relação com FEATURE-020

FEATURE-020 (Turn Integrity) consome o resultado 019 para validação estrutural
do turno (messageId/correlation, payload×status, orphan exact). Não altera a
cobertura nem o contrato 019.
