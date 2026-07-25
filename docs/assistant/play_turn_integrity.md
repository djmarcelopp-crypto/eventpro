# PLAY Turn Integrity (FEATURE-020)

Camada **somente leitura** pós-pipeline (após FEATURE-018).

Valida consistência estrutural entre artefatos do turno PLAY
(015 Evidence Explorer, 019 Link Coverage, 016 Decision Brief,
017 Guided Follow-ups, 018 Follow-up Continuity) — **sem reparar**,
**sem bloquear** a reply, **sem** leitura textual / factual.

> **Não** é módulo do Planner (`PlayModuleId`).
> Sem HTTP / SDK / IA externa / migrations / writes / safe actions.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Fluxo

```
… → 015 → 019 → 016 → 017 → 018
  → Turn Integrity (FEATURE-020, 1×; fora do Planner)
  → Grounded Context Pack (FEATURE-021; gate em 020)
  → apresentação PLAY
```

## Domínio

`lib/features/assistant/domain/play_turn_integrity/`

- `PlayTurnIntegrityIssue` (`pti|<hex16>`) — `relatedArtifactKey` **opaco** hex16 (`^[0-9a-f]{16}$`); factory `related(relatedMaterial:)` digere o material; IDs brutos rejeitados
- `PlayTurnIntegrityReport` deduplica por `issue.dedupeKey` antes de ordenar/ID
- `PlayTurnIntegrityReport` (`ptir|<hex16>`)
- Catálogo fechado: **22** códigos (17 error + 5 `*UpstreamLimitation` warning)
- Engine determinística + facade capability-gated
- Digest: namespace sobre `playResponseStableDigest` (FEATURE-014)

**Proibido no domínio:** Flutter, GoRouter, `AppRoutes`, `presentation/*`,
leitura de `data`/`message`/`rawText`, IDs upstream em claro em `relatedArtifactKey`.

## Regras

- Payload incoerente → `*PayloadMismatch` (error) e **suprime** warning daquele artefato
- Exact 019→015: 015 legível = `available`/`partial` + bundle não vazio +
  `messageId` alinhado + sem conflito bilateral de `correlationId`
- Orphan exact: 1 issue por par `sourceLinkId`+`evidenceItemId` (após dedupe)

## Contadores

Construção (facade): `turnIntegrityReportsBuilt`, `Consistent`, `Limited`,
`Inconsistent`, `IssuesBuilt`, `Errors`, `Warnings`, `Fallbacks`.

Interação: `turnIntegrityPanelsViewed` — só expansão real fechado→aberto de
painel funcional (`consistentWithLimitations` / `inconsistent`); idempotente
por `messageId`. `internalFallback` sem painel expansível **não** incrementa.

## Capabilities

- `canPlayTurnIntegrity` / `canPlayTurnIntegrityDebug` (default `false`)
- `localPlayUi()`: principal on; debug só `demoFriendly: true`
- Factory: `localPlayTurnIntegrity()` (cap permanece false)

## UI

| Status | Indicador |
|--------|-----------|
| `consistent` | `Rastreabilidade consistente` (sem painel) |
| `consistentWithLimitations` | `Rastreabilidade parcial` + painel |
| `inconsistent` | `Verificação estrutural necessária` + painel |
| `internalFallback` | `Validação estrutural indisponível` (sem painel) |

Tooltip obrigatório: *Validação estrutural; não confirma a veracidade dos dados.*

## Testes

- `assistant_play_turn_integrity_test.dart`
- `play_turn_integrity_widget_test.dart`

## Relação com FEATURE-021

FEATURE-021 consome o resultado 020 como gate fail-closed e não altera o
contrato de Turn Integrity.
