# PLAY Follow-up Continuity (FEATURE-018)

Camada **efêmera e tipada** pós–Guided Follow-ups (FEATURE-017).

Associa causalmente um envio manual do usuário a um chip de pergunta guiada
selecionado no turno anterior, sem autoenvio, sem persistência e sem alterar
classifier / Planner / reply / blueprint / evidence / brief / 017.

> **Não** é módulo do Planner (`PlayModuleId`).
> **Não** altera ERP / agenda / lifecycle / preparation / daily.
> **Não** autoenvia, não executa tools, Safe Actions ou writes.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo de tools permanece **225**.
> `schemaVersion` **12**.

## Fluxo

```
… → Guided Follow-ups (017, 1×/turno)
  → chip → preenche composer (017) + arma âncora (018, se cap on)
  → envio manual
  → user message SEM continuity
  → originState no controller
  → pending → inFlight (generation capturada)
  → pipeline … → 017 → facade 018 (1× no fim do turno normal)
  → se attached: copyWith na user + mesma continuity no PLAY
```

## Estado (controller)

Estado explícito (não uma fase mutável única):

- `pendingAnchor`
- `inFlightAnchor`
- `anchorGeneration` (token monotônico)
- `restoredAfterFailure`

Fase **derivada**: `none` | `armed` | `inFlight` | `restoredAfterFailure`.

## Matriz de conclusão

| Resultado | Âncora | Mensagens |
|-----------|--------|-----------|
| `attached` | consome só `inFlight`; preserva `pending` nova | continuity em user + PLAY |
| `noPendingAnchor` | none | sem continuity |
| `stale` / `mismatch` / `capabilityDisabled`+anchor | descarta só `inFlight`; preserva `pending` | sem continuity |
| `internalFallback` / throw | restore só se generation ok e sem `pending` nova | sem continuity |
| `clearConversation` durante voo | invalida anexação/restore; generation++ | sem continuity |

## Domínio

`lib/features/assistant/domain/play_follow_up_continuity/`

- `PlayFollowUpAnchor` (`pfa|<hex16>`; text só catálogo 017)
- `PlayFollowUpContinuation` (`pfc|<hex16>`)
- `PlayFollowUpOriginState` (`available` / `stale` / `mismatched`) — calculado no controller
- Engine + Facade determinísticas; **sem** set permanente de anchors consumidas
- Digest: namespace sobre `playResponseStableDigest` (014)

## Capabilities

- `canPlayFollowUpContinuity` / `canPlayFollowUpContinuityDebug` (default `false`)
- `localPlayUi()`: principal = `enableCognitivePanels`; debug = `demoFriendly`
- Factory: `localPlayFollowUpContinuity()` (caps off)

Cap off: seleção 017 preenche composer **sem** armar; envio com anchor
capturada → discard fail-closed.

## Observabilidade

**Facade:** `followUpContinuitiesAttached`, `followUpContinuityNoPending`,
`followUpContinuityStale`, `followUpContinuityMismatched`,
`followUpContinuityFallbacks`

**Controller (eventos):** `followUpAnchorsArmed`, `Replaced`, `Cancelled`,
`Consumed`, `Restored`, `StaleDiscarded`, `MismatchDiscarded`

`clearConversation` **não** zera acumulados.

## Testes

- `assistant_play_follow_up_continuity_test.dart`
- `play_follow_up_continuity_widget_test.dart`
