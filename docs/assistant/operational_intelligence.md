# Operational Intelligence (INT-035)

Orquestrador de **inteligência operacional** do PLAY.

> Esta sprint **NÃO** cria novos dados de domínio.
> **NÃO** executa · **NÃO** recomenda · **NÃO** diagnostica sozinha.
> **NÃO** altera Workflow / Timeline / Memory.
> **NÃO** cria Draft · **NÃO** dispara Safe Actions.
> Apenas **orquestra** motores existentes numa visão consolidada.
> Sem HTTP / SDK / IA externa / migrations / persistência.
> Compatível com AI-014…INT-034.
> `schemaVersion` **12**.

## Domain (CP-1)

Arquivos em `lib/features/assistant/domain/intelligence/`:

| Arquivo | Conteúdo |
|---------|----------|
| `operational_intelligence.dart` | OperationalIntelligence |
| `intelligence_state.dart` | OverallStatus + OperationalState |
| `intelligence_summary.dart` | IntelligenceSummary |
| `intelligence_engine.dart` | LocalOperationalIntelligenceEngine |
| `intelligence_facade.dart` | LocalIntelligenceFacade |
| `intelligence_observation.dart` | IntelligenceObservation |
| `intelligence_manager.dart` | LocalIntelligenceManager |
| `intelligence_snapshot.dart` | OperationalIntelligenceSnapshot |

Barrel: `intelligence.dart`

## Engine (CP-2)

`buildOperationalState` · `refreshOperationalState` ·
`findOperationalState`

## Snapshot (CP-3)

Consolida (somente leitura):

Conversation · Session · Context · Memory · Workflow ·
Timeline · Recommendations · Insights · SafeActions

## Operational State (CP-4)

overallStatus · workflowHealth · sessionHealth · riskLevel ·
pendingActions · criticalItems · nextSuggestedStep ·
confidence · generatedAt

## Overall Status (CP-5)

HEALTHY · ATTENTION · WARNING · CRITICAL

## Summary (CP-6)

Status geral · Workflow · Sessão · Memórias críticas ·
Recomendações críticas · Insights críticos · Pendências ·
Próxima etapa

## Capability (CP-7)

`canOperationalIntelligence` — default **false**

Factory: `AssistantCapabilities.localOperationalIntelligence()`

## Observability (CP-8)

`IntelligenceObservation`: generated · refreshes ·
criticalStates · healthyStates · duration

## Tools (CP-9)

| Tool | Nota |
|------|------|
| `assistant.operationalIntelligence` | visão consolidada |
| `assistant.intelligenceSummary` | resumo |
| `assistant.refreshOperationalState` | regenerar |
| `assistant.operationalStatus` | status curto |
| `assistant.findOperationalState` | busca |

Catálogo: **215** tools.

## Integration (CP-10)

```
Conversation → Session → Context → Memory → Workflow → Timeline
  → Recommendation → Insight → Operational Intelligence → Usuário
```

Somente leitura dos motores anteriores.

## Exemplos (CP-11)

- "Estado operacional saudável."
- "Há duas pendências críticas."
- "Workflow parado."
- "Existem recomendações aguardando decisão."
- "Memórias críticas expirando."
- "Contexto suficiente para continuar."

## Non-goals

- Executar writes no ERP
- Alterar Workflow / Timeline / Memory
- Criar Draft / disparar Safe Actions
- Persistência / HTTP / SDK / IA externa
