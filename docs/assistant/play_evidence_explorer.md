# PLAY Evidence Explorer (FEATURE-015)

Camada **somente leitura** pós–Response Builder (FEATURE-014).

Transforma `PlayResponseBlueprint` (itens + `evidenceRefs` + `limitations`) em
`PlayEvidenceBundle` rastreável para a UI — **sem** criar fatos, **sem**
reconsultar módulos, **sem** alterar `replyText` / blueprint.

> **Não** é módulo do Planner (`PlayModuleId`).
> **Não** altera ERP / agenda / lifecycle / preparation / daily.
> Sem HTTP / SDK / IA externa / migrations / writes / safe actions.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Fluxo

```
… → PLAY Response Builder (FEATURE-014)
  → Evidence Explorer (1×/turno; fora do Planner)
  → Evidence Link Coverage (FEATURE-019; consome 015 + tool references)
  → Decision Brief (FEATURE-016, post-process; input = só 015)
  → apresentação PLAY → UI (chip por mensagem)
```

## Domínio

`lib/features/assistant/domain/play_evidence_explorer/`

- Modelos imutáveis (`PlayEvidenceBundle` / `Group` / `Item` / `SourceRef`)
- `PlayEvidenceSectionRef` (id + `PlayResponseSectionKind` + `displayOrder`)
- `PlayEvidenceLimitation` (fonte canônica: `blueprint.limitations`)
- `PlayEvidenceLinkIntent` tipado (sem path / Flutter / rotas)
- Engine determinística + facade capability-gated
- Digest: delega a `playResponseStableDigest` (FEATURE-014)
- Seção `evidence` classificatoriamente **neutra** (`unclassified`; sem badge)
- Dedupe por precedência: `limitation > correlation > fact > unclassified`

**Proibido no domínio:** Flutter, GoRouter, `AppRoutes`, `presentation/*`.

## Apresentação

- `PlayEvidenceRouteResolver` → `AppRoutes.*` (allowlist fechada)
- Chip **“Ver evidências (N)”** na mensagem PLAY do turno
- Bundle associado à mensagem específica; `clearConversation` remove associações

## Allowlist v1

`client` · `quote` · `agendaBlock` · `equipment` · `contract` · `invoice`

Contrato: `AppRoutes.contractDetail(id)`. Sem `event`.

## Capabilities

- `canPlayEvidenceExplorer` / `canPlayEvidenceExplorerDebug` (default `false`)
- `localPlayUi()`: principal on; debug só `demoFriendly: true`
- Factory: `localPlayEvidenceExplorer()` (cap permanece false)

## Observabilidade

**Construção (facade):** `evidenceBundlesBuilt`, `evidenceGroupsBuilt`,
`evidenceItemsBuilt`, `duplicateEvidenceCollapsed`, `linkIntentsEmitted`,
`unavailableSources`, `evidenceFallbacks`

**Interação / apresentação (UI):** `evidencePanelsViewed`, `evidenceItemsExpanded`,
`sourceLinksResolved` (somente rota válida; idempotente)

## Testes

- `assistant_play_evidence_explorer_test.dart`
- `play_evidence_explorer_widget_test.dart`

## Relação com FEATURE-019

FEATURE-019 consome o resultado 015 para associação exact quando o bundle está alinhado.
O Decision Brief (016) permanece no contrato 015 — não recebe coverage 019.

## Relação com FEATURE-019

FEATURE-019 consome o resultado 015 para associação exact quando o bundle está alinhado.
O Decision Brief (016) permanece no contrato 015 — não recebe coverage 019.
