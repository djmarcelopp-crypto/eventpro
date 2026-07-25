# PLAY AI Disclosure & Consent Gate (FEATURE-022)

Camada local e determinística que informa categorias estruturais do
`PlayGroundedContextPack` (FEATURE-021) e exige consentimento explícito
antes de uma **futura** operação de IA.

> `causesTransmission = false` · `invokesProvider = false` (imutáveis).
> Sem HTTP / SDK / LLM / API key / `AssistantModelRequest`.
> Sem transmissão e sem consumo do receipt nesta feature.
> **Não** é módulo do Planner (`PlayModuleId`).
> Catálogo **225**. Schema **12**.

## Fluxo

```
… → 021 Grounded Context Pack (1×)
  → prepareDisclosure() (FEATURE-022, 1×; destino injetado; fora do Planner)
  → apresentação PLAY
       ↳ CTA “Revisar uso de IA” → diálogo de transparência
       ↳ deny / grantOnce / revoke (controller; efêmero)
```

## Fronteira 021

Único adapter importa modelos 021. Engine/facade recebem somente
`PlayAiConsentPackProjection` (sem `entry.text`).

## Destino

Kinds: `localMock` · `onDevice` · `remoteProvider` (kind arquitetural).
Catálogo produtivo v1: somente `localMock` e `onDevice` com identidade coerente.
Sem entrada remota confiável via DI → `remoteProvider` é inelegível.
Sem provider remoto fictício (Acme/OpenAI/Anthropic) nesta wave.
IDs `paid|<hex16>`. Região/retenção/treinamento fechados (`otherApproved` inelegível).
No máximo um receipt `grantedOnce` ativo por conversa.
`denied`/`revoked` no contexto atual podem reautorizar; `invalidated` histórico não.

## IDs

- destino `paid|…`
- disclosure `paim|…`
- receipt `paic|…` (sem timestamp)

## UI

CTA **Revisar uso de IA** · diálogo **Como o PLAY usará IA**.
Sem seleção de provider nesta feature. Sem “lembrar escolha”.

## Testes

- `assistant_play_ai_disclosure_consent_test.dart`
- `play_ai_disclosure_consent_widget_test.dart`


## Geração de consentimento

A geração vive apenas no controller e nos receipts de decisão.
`prepareDisclosure()` não carrega geração — disclosure não autoriza.

## Próxima fronteira

FEATURE-023 — Consented Request Envelope (gesto pós-grant; sem consumo do receipt).

## FEATURE-024

Execução local autorizada consome o grant 022 (`consentConsumed`) e a preparação 023 (`preparationConsumed`) somente no callback de invoke.
