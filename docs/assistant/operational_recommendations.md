# Operational Recommendations (INT-033)

Motor de **sugestões** operacionais do PLAY.

> Esta sprint **NÃO** executa ações.
> **NÃO** altera Workflow / Timeline / Memory / Context.
> **NÃO** cria Drafts.
> Apenas recomenda.
> Sem HTTP / SDK / IA externa / migrations.
> Compatível com AI-014…INT-032.
> `schemaVersion` **12**.

## Domain (CP-1)

Arquivos em `lib/features/assistant/domain/recommendations/`:

| Arquivo | Conteúdo |
|---------|----------|
| `recommendation.dart` | Recommendation |
| `recommendation_type.dart` | RecommendationType |
| `recommendation_priority.dart` | RecommendationPriority |
| `recommendation_reason.dart` | RecommendationReason |
| `recommendation_summary.dart` | resumo |
| `recommendation_engine.dart` | LocalRecommendationEngine |
| `recommendation_facade.dart` | LocalRecommendationFacade |
| `recommendation_observation.dart` | RecommendationObservation |
| `recommendation_manager.dart` | LocalRecommendationManager |

Barrel: `recommendations.dart`

## Engine (CP-2)

`generateRecommendations` · `dismissRecommendation` ·
`acceptRecommendation` · `findRecommendations`

Accept/dismiss apenas marcam flags in-memory — **não** criam Draft.

## Recommendation (CP-3)

recommendationId · correlationId · workflowId · sessionId ·
priority · type · title · description · reason · source ·
createdAt · expiresAt · accepted · dismissed

## Types (CP-4)

NEXT_STEP · RISK · REMINDER · OPTIMIZATION · FOLLOW_UP ·
MISSING_INFORMATION · WAITING_CONFIRMATION · SYSTEM

## Priority (CP-5)

LOW · NORMAL · HIGH · CRITICAL

## Reason (CP-6)

origin · confidence · relatedContext · relatedMemory ·
relatedTimeline · relatedWorkflow

## Summary (CP-7)

Total · Críticas · Pendentes · Aceitas · Descartadas ·
Última recomendação

## Capability (CP-8)

`canOperationalRecommendations` — default **false**

Factory: `AssistantCapabilities.localOperationalRecommendations()`

## Observability (CP-9)

`RecommendationObservation`: generated · accepted · dismissed ·
expired · critical · duration

## Tools (CP-10)

| Tool | Nota |
|------|------|
| `assistant.operationalRecommendations` | ≠ INT-015 `assistant.recommendations` |
| `assistant.recommendationSummary` | resumo |
| `assistant.acceptRecommendation` | acknowledge only |
| `assistant.dismissRecommendation` | descartar |
| `assistant.findRecommendation` | busca |

Catálogo: **205** tools.

## Integration (CP-11)

```
Conversation → Session → Context → Memory → Workflow → Timeline
  → Recommendation Engine → Usuário
```

Somente leitura dos domínios anteriores.

## Exemplos (CP-12)

- "Há uma Safe Action pendente."
- "Existem Drafts aguardando aprovação."
- "O Workflow está parado há 3 dias."
- "Existe informação crítica expirando."
- "O cliente ainda não confirmou o contrato."
- "O evento não possui cronograma."
- "Nenhum responsável foi definido."

## Non-goals

- Executar writes no ERP
- Alterar Workflow / Timeline / criar Draft
- Persistência / HTTP / SDK / IA externa
