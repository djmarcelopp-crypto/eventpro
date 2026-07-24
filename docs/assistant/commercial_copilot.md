# Commercial Copilot (FEATURE-001)

Primeiro módulo de **negócio** do PLAY sobre a infraestrutura cognitiva.

> Esta feature **NÃO** executa ações.
> **NÃO** altera ERP · **NÃO** gera orçamento · **NÃO** cria contratos.
> **NÃO** cria Drafts · **NÃO** dispara Safe Actions.
> Apenas analisa contexto comercial (sinais, riscos, oportunidades).
> Sem HTTP / SDK / IA externa / migrations / persistência.
> Compatível com AI-014…INT-035.
> `schemaVersion` **12**.

## Domain (CP-01)

Arquivos em `lib/features/assistant/domain/commercial/`:

| Arquivo | Conteúdo |
|---------|----------|
| `commercial_context.dart` | CommercialContext |
| `commercial_summary.dart` | CommercialSummary |
| `commercial_signal.dart` / `commercial_signal_type.dart` | sinais |
| `commercial_opportunity.dart` / `commercial_opportunity_type.dart` | oportunidades |
| `commercial_risk.dart` / `commercial_risk_type.dart` | riscos |
| `commercial_status.dart` | CommercialStatus + severity |
| `commercial_snapshot.dart` | snapshot consolidado |
| `commercial_engine.dart` | LocalCommercialEngine |
| `commercial_facade.dart` | LocalCommercialFacade |
| `commercial_manager.dart` | LocalCommercialManager |
| `commercial_observation.dart` | CommercialObservation |

Barrel: `commercial.dart`

## Context (CP-02)

Cliente · Evento · Cidade · Local · Data · Horário · Público ·
Tipo · Responsável · Observações · Confidence · Source

## Signals (CP-03)

CLIENT_NEW · CLIENT_RECURRENT · EVENT_URGENT · EVENT_VIP ·
FOLLOWUP_REQUIRED · MISSING_INFORMATION · APPROVAL_PENDING ·
MANY_CHANGES · DEADLINE_SHORT

## Risks (CP-04)

LOCATION_UNDEFINED · SCHEDULE_MISSING · CONTRACT_PENDING ·
PAYMENT_PENDING · EQUIPMENT_INCOMPLETE · RESOURCE_SHORTAGE ·
DEADLINE_RISK · UNKNOWN_REQUIREMENTS

Campos: severity · confidence · description · relatedWorkflow · relatedMemory

## Opportunities (CP-05)

LED_PANEL · PREMIUM_LIGHTING · GENERATOR · STREAMING · DRONE ·
SPECIAL_EFFECTS · ROOF_STRUCTURE · BACKUP_POWER · RECORDING · LIVESTREAM

Campos: confidence · justification · estimatedImpact · recommendation

## Snapshot (CP-06)

Context · Signals · Risks · Opportunities · Recommendations · Insights

## Summary (CP-07)

Situação · Cliente · Evento · Pendências · Riscos · Oportunidades ·
Próxima ação · Próximo contato · Nível da oportunidade

## Engine (CP-08)

`buildCommercialContext` · `detectSignals` · `detectRisks` ·
`detectOpportunities` · `generateSummary` · `buildSnapshot`

## Capability (CP-09)

`canCommercialCopilot` — default **false**

Factory: `AssistantCapabilities.localCommercialCopilot()`

Observação: contextsGenerated · signalsDetected · risksDetected ·
opportunitiesDetected · summariesGenerated · snapshotsGenerated · duration

## Tools (CP-10)

| Tool | Nota |
|------|------|
| `assistant.commercialContext` | contexto |
| `assistant.commercialSummary` | resumo |
| `assistant.commercialSignals` | sinais |
| `assistant.commercialRisks` | riscos |
| `assistant.commercialOpportunities` | oportunidades |

Catálogo: **220** tools.

## Integration (CP-11)

```
Conversation → Session → Context → Memory → Workflow → Timeline
  → Recommendation → Insight → Operational Intelligence
  → Commercial Copilot → Usuário
```

Somente leitura.

## Non-goals

- Executar writes / gerar orçamento / criar contrato
- Criar Draft / disparar Safe Action
- Persistência / HTTP / SDK / IA externa
