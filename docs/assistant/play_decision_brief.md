# PLAY Decision Brief (FEATURE-016)

Camada **somente leitura** pós–Evidence Explorer (FEATURE-015).

Fecha o turno PLAY em um `PlayDecisionBrief` executivo e determinístico a partir de
`PlayResponseBlueprint` (014) + `PlayEvidenceExplorerResult` (015) — **sem** criar
fatos, **sem** reconsultar módulos, **sem** alterar `replyText` / blueprint / evidence.

> **Não** é módulo do Planner (`PlayModuleId`).
> **Não** é `domain/decision/` (Safe Action CP-6/7).
> **Não** altera ERP / agenda / lifecycle / preparation / daily.
> Sem HTTP / SDK / IA externa / migrations / writes / safe actions.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Fluxo

```
… → PLAY Response Builder (FEATURE-014)
  → Evidence Explorer (FEATURE-015, 1×/turno)
  → Decision Brief (FEATURE-016, 1×/turno; fora do Planner)
  → Guided Follow-ups (FEATURE-017, 1×/turno; chips; fill composer)
  → apresentação PLAY → UI (chip por mensagem)
```

## Domínio

`lib/features/assistant/domain/play_decision_brief/`

- Modelos imutáveis (`PlayDecisionBrief` / `Section` / `Item` / `EvidenceRef`)
- `PlayDecisionBriefCoverageSummary` tipado (**não** é item semântico; fora de `itemCount`)
- Engine determinística + facade capability-gated
- Digest: delega a `playResponseStableDigest` (FEATURE-014) via namespace 016
- Attention: seções `highlights`/`timeline` + allowlist exata de `originType`
- Vínculo 014→015 estrutural apenas (`evidenceRef.id` / `item.id` / origem única)
- Caps: attention 5 · correlations 3 · limitations 3 · total semântico 11
- Evidências únicas via `bundle.allItems` (nunca grupos como identidade)

**Proibido no domínio:** Flutter, GoRouter, `AppRoutes`, `presentation/*`,
matching por texto/claim/similaridade, limitações inventadas por baixa cobertura,
consumo de `planModuleIds`.

## Apresentação

- Chip **“Ver brief decisório (N)”** (`N` = `itemCount` semântico)
- Painel expansível associado à mensagem PLAY do turno
- Seção Cobertura renderiza `coverageSummary` (contagens tipadas)
- `clearConversation` remove associações; **não** zera contadores cumulativos

## Capabilities

- `canPlayDecisionBrief` / `canPlayDecisionBriefDebug` (default `false`)
- `localPlayUi()`: principal on; debug só `demoFriendly: true`
- Factory: `localPlayDecisionBrief()` (cap permanece false)

## Observabilidade

**Construção (facade):** `decisionBriefsBuilt`, `decisionBriefSectionsBuilt`,
`decisionBriefItemsBuilt`, `decisionBriefEvidenceRefsLinked`,
`decisionBriefDuplicatesCollapsed`, `decisionBriefPartial`, `decisionBriefFallbacks`

**Interação (UI):** `decisionBriefsViewed`, `decisionBriefItemsExpanded`

## Testes

- `assistant_play_decision_brief_test.dart`
- `play_decision_brief_widget_test.dart`

Consumida por FEATURE-017 (Guided Follow-ups) quando o brief é legível; ver `play_guided_follow_ups.md`.
