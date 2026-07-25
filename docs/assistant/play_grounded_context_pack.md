# PLAY Grounded Context Pack (FEATURE-021)

Pacote de contexto **grounded**, determinístico, imutável e limitado,
composto **após** FEATURE-020 para futura integração de IA.

> Conteúdo = **dado não confiável**.
> `externalTransmissionAllowed = false` (imutável).
> Sem HTTP / SDK / LLM / API key / `toProviderPayload`.
> Sem raw user message.
> **Não** é módulo do Planner (`PlayModuleId`).
> Catálogo **225**. Schema **12**.

## Fluxo

```
… → 020 Turn Integrity (1×)
  → Grounded Context Pack (FEATURE-021, 1×; fora do Planner)
  → apresentação PLAY
```

## Gate

- 020 fail-closed (report + coerência status×issues + ids alinhados)
- 014 `PlayResponseCompositionResult` com blueprint utilizável:
  `blueprint != null && !empty && (limitations.isNotEmpty || itemCount > 0)`
- `empty == true` com conteúdo → bloqueia

## Allowlist

014 / 015 / 016 / 018 (fatos). 019 = proveniência estrutural apenas.
017 não alimenta fatos.

## Orçamento

32 entries · quotas por kind · 600 scalars/entry · 12.000 totais · 16 sources.

## IDs

- `pgcs|<hex16>` · `pgce|<hex16>` · `pgcp|<hex16>` (materiais R3/R1 digeridos)
- pgcs: `sourceKind|associationKind|opaqueSourceIdentity|orderedOpaqueEvidenceKeys|consulted`
- `consulted` no material pgcs: `1` ou `0`
- pgcp usa `integrityReportKey` (hex16 opaco) — nunca `ptir|…` bruto
- pgcp inclui também `duplicatesCollapsed|continuityRejected|sourcesExcludedByBudget`
- Entry: texto já sanitizado; digest/scalar derivados internamente
- Sources nativas (014/015/016/018) usam `associationKind=none`
- Seção `PlayResponseSectionKind.limitations` não vira `responseFact`

## UI

Somente painel **debug gated** (sem chip, sem texto integral, sem viewed).

## Testes

- `assistant_play_grounded_context_pack_test.dart`
- `play_grounded_context_pack_widget_test.dart`


## Sucessor

FEATURE-022 (AI Disclosure & Consent) consome somente projeção estrutural deste pack; nunca transmite; nunca cria `AssistantModelRequest`.
