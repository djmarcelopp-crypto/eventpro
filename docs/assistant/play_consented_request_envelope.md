# PLAY Consented Request Envelope (FEATURE-023)

Camada local e determinística que prepara, em memória, um envelope de
solicitação de IA protegido por autorização efêmera da FEATURE-022.

> `causesTransmission = false` · `invokesProvider = false` ·
> `consumesConsent = false` · `persistsEnvelope = false`.
> Sem HTTP / SDK / LLM / API key / `AssistantModelRequest`.
> **Não** consome `remainingUses`. **Não** roda no pipeline de turno.
> Catálogo **225**. Schema **12**.

## Fluxo

```
022 grant (gesto) → CTA “Preparar solicitação de IA”
  → prepare() 1× (facade 023; domínio puro)
  → lease (pcrl) + envelope (pcre) em memória
  → banner “Solicitação preparada — ainda não enviada”
```

Zero preparação em `PlayLocalPipeline.process()`, deny ou revoke.

## Fronteiras

- Adapter pack: único importador 021.
- Adapter consent: único importador 022.
- Engine/facade: somente tipos 023.

## Inventário

28/28 (16 domínio + 1 doc + 2 testes + 9 modificados).
`play_local_pipeline.dart` intocado.

## FEATURE-024

Execução local autorizada consome o grant 022 (`consentConsumed`) e a preparação 023 (`preparationConsumed`) somente no callback de invoke.
