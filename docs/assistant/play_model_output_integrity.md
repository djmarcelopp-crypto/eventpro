# PLAY Model Output Integrity Gate (FEATURE-025)

Deterministic structural gate after FEATURE-024 terminals. Reviews opaque expected/actual projection facts, never rewrites 024 output. Presentation is gated via `PlayModelOutputPresentationViewModel`; widgets never fall back to `Output.text`.

## Caps

- `canPlayModelOutputIntegrity` (default false; `localPlayUi` on)
- `canPlayModelOutputIntegrityDebug`

## Flow

```
024 terminal → ownership gates → projection adapter → facade.review() 1×
  → ownership gates → atomic copyWith(024 + 025)
```

Cap off → facade 0×, legacy 024 patch only. `play_local_pipeline.dart` is untouched.

## Opaque keys

Domain maps/debug use `messageKey` / `planKey` / `recordKey` / `outputKey` / `correlationKey` (hex16). Upstream `paep|` / `paer|` / `paeo|` / raw `messageId` stay in the controller boundary only.

## Status matrix (summary)

| Status | review | displayText |
|--------|--------|-------------|
| capabilityDisabled | null | legacy 024 |
| prerequisitesUnavailable / internalFallback | null | null |
| verified / verifiedWithCaution | required | allowed |
| rejected / notApplicable | required | null |

Output 024 is always preserved on the message model when present.
