# Operational Insights (INT-034)

Motor de **diagnósticos** operacionais do PLAY.

> Esta sprint **NÃO** executa ações.
> **NÃO** recomenda ações específicas.
> **NÃO** altera Workflow / Timeline / Memory / Context / Recommendations.
> Apenas interpreta e consolida visão diagnóstica.
> Sem HTTP / SDK / IA externa / migrations / persistência.
> Compatível com AI-014…INT-033.
> `schemaVersion` **12**.
> Domínio `domain/insights/` (plural) ≠ AI-011 `domain/insight/`.

## Domain (CP-1)

Arquivos em `lib/features/assistant/domain/insights/`:

| Arquivo | Conteúdo |
|---------|----------|
| `insight.dart` | Insight |
| `insight_type.dart` | InsightType |
| `insight_severity.dart` | InsightSeverity |
| `insight_source.dart` | InsightSource |
| `insight_summary.dart` | resumo |
| `insight_engine.dart` | LocalInsightEngine |
| `insight_facade.dart` | LocalInsightFacade |
| `insight_observation.dart` | InsightObservation |
| `insight_manager.dart` | LocalInsightManager |

Barrel: `insights.dart`

## Engine (CP-2)

`generateInsights` · `findInsights` ·
`dismissInsight` · `refreshInsights`

Dismiss apenas marca flag in-memory — **não** altera outros domínios.

## Insight (CP-3)

insightId · correlationId · workflowId · sessionId ·
type · severity · title · description · sources ·
confidence · createdAt · updatedAt · dismissed

## Types (CP-4)

WORKFLOW_HEALTH · SESSION_HEALTH · MEMORY_HEALTH ·
TIMELINE_HEALTH · RISK_ANALYSIS · PROGRESS ·
CONSISTENCY · SYSTEM

## Severity (CP-5)

INFO · WARNING · HIGH · CRITICAL

## Source (CP-6)

Context · Session · Memory · Workflow · Timeline · Recommendation

## Summary (CP-7)

Ativos · Warnings · Críticos · Descartados · Última atualização

## Capability (CP-8)

`canOperationalInsights` — default **false**

Factory: `AssistantCapabilities.localOperationalInsights()`

## Observability (CP-9)

`InsightObservation`: generated · dismissed · critical ·
warning · active · duration

## Tools (CP-10)

| Tool | Nota |
|------|------|
| `assistant.operationalInsights` | ≠ AI-011 `assistant.insights` |
| `assistant.insightSummary` | resumo |
| `assistant.findInsight` | busca |
| `assistant.dismissInsight` | descartar diagnóstico |
| `assistant.refreshInsights` | regenerar |

Catálogo: **210** tools.

## Integration (CP-11)

```
Conversation → Session → Context → Memory → Workflow → Timeline
  → Recommendation → Insight Engine → Usuário
```

Somente leitura dos domínios anteriores.

## Exemplos (CP-12)

- "Workflow consistente."
- "Existem duas recomendações críticas relacionadas ao mesmo evento."
- "Há memória crítica sem atualização."
- "Timeline apresenta lacunas."
- "Workflow apresenta baixa evolução."
- "Contexto suficiente para continuar."

## Non-goals

- Executar writes no ERP
- Recomendar ações (isso é INT-033)
- Alterar Workflow / Timeline / Memory
- Persistência / HTTP / SDK / IA externa
