# Assistente EventPRO — Workflow Engine (AI-016)

Motor determinístico que compõe **pipelines existentes** em uma sequência
ordenada, sem duplicar Read / Insight / Action / Confirmation / Transaction
Execution / Audit.

## Ciclo

```
Intent (multi-step)
  → WorkflowIntentResolver
  → WorkflowPlanner
       → WorkflowDefinitionRegistry.find(recipe)
       → ExecutionPlan (from Definition + requestId)
       → toWorkflow()  // bridge compatível
  → WorkflowExecutor
       → WorkflowExecutionState (imutável)
       → StepRegistry.handlerFor(kind)
       → pipeline existente (via bridge)
       → StepResult por etapa
       → interrompe se required step falha
  → WorkflowResult → Formatter → AssistantResponse
```

## Contratos novos (desacoplamento)

| Contrato | Papel |
|----------|--------|
| `WorkflowDefinition` | Recipe declarativa (id + steps), sem `requestId` |
| `WorkflowDefinitionRegistry` | Catálogo de definitions (receitas concretas) |
| `ExecutionPlan` | Plano request-scoped gerado a partir da definition |
| `StepResult` | Resultado de uma etapa (`StepOutcome` = alias) |
| `WorkflowExecutionState` | Snapshot imutável do progresso no executor |

O **Planner não conhece receitas concretas** — só resolve intent → registry → plan.
As recipes vivem em `LocalAssistantWorkflowDefinitionRegistry.defaults()`.

## Step Registry

`LocalAssistantWorkflowStepRegistry` é um mapa extensível
`StepKind → StepHandler`. Novos kinds/handlers são registrados sem switch
gigante. A bridge (`LocalAssistantWorkflowBridge`) apenas **delega** aos
serviços já existentes.

## Executor

Percorre etapas em ordem via `WorkflowExecutionState`; não conhece regras
de negócio. Em falha de etapa `required` ou `interrupt=true`, para e marca
`interrupted`.

## Contexto

`AssistantWorkflowContext` é imutável (`put` / `putAll` retornam cópia).
Outputs estruturados (ex.: `confirmationResult`, `auditResult`) são
compartilhados entre etapas e podem ser elevados ao `AssistantResponse`.

## Recipes iniciais (Definition Registry)

| Definition id | Etapas |
|---------------|--------|
| `confirmationStatusThenAudit` | confirmation(status) → audit |
| `confirmationCreateThenAudit` | confirmation(create) → audit |
| `reviewQuotesThenOpenLast` | insight(last) → action(openLast) |
| `findClientThenCreateQuote` | business(FIND_CLIENT) → business(CREATE_QUOTE) |
| `findEventThenOpenEvent` | business(FIND_EVENT) → business(OPEN_EVENT) |
| `findQuoteThenFindContract` | business(FIND_QUOTE) → business(FIND_CONTRACT) |

## Business integration (AI-017)

`StepKind.business` é atendido por `AssistantWorkflowBusinessBridge`, que
delega a `AssistantBusinessGateway` via registry extensível. Ver
[business_workflows.md](business_workflows.md).

Referências (`ClientReference`, …) fluem no `WorkflowContext` sem modelos ERP.

## Business capabilities (AI-018)

Antes da execução, o Planner resolve capabilities declarativas
(`FindClient`, `CreateQuote`, …) via
`AssistantBusinessCapabilityResolver`, com
`CapabilityResolutionStatus`, `AssistantBusinessCapabilityVersion`,
`AssistantBusinessCapabilityCategory` e `CapabilityExecutionNode` no
`ExecutionPlan`. Ver [business_capabilities.md](business_capabilities.md).

## Business commands (AI-019)

Antes das capabilities, o Planner resolve **commands** via
`operationCode`. O **CommandResolver** é o único responsável por
resolver a Capability correspondente. Ver
[business_commands.md](business_commands.md).

Fluxo:

`Definition → Command(by operationCode) → CommandResolver(→Capability) → Capability Resolver → ExecutionPlan`

AR-002: `ExecutionPlan.toWorkflow()` **preserva** `commandExecutionNodes`,
`resolvedCommands`, `capabilityExecutionNodes` e `resolvedCapabilities` no
`AssistantWorkflow`. O executor **ainda não executa** esses nodes — apenas
os disponibiliza no `AssistantWorkflowContext` inicial.

## Multimodal inputs (AI-020)

Antes da interpretação, o intake pode passar pelo
`LocalAssistantInputPipeline` (opt-in). Ver
[multimodal_inputs.md](multimodal_inputs.md).

Texto normalizado segue ao Intent/Command. Imagem/áudio/documento sem
processor retornam `requiresProcessing` e não viram texto vazio.

## Context Engine (AI-021)

Opt-in: Conversation → Memory → Context Builder → Execution Context
antes da interpretação. Ver [context_engine.md](context_engine.md).
Não altera execução de workflow/commands; apenas alimenta rastreabilidade
e memória conversacional in-memory.

## Gateway Intelligence (AI-022)

Opt-in: descoberta de clientes/eventos/orçamentos/… via
`AssistantGatewayIntelligence` antes do Intent/Command. Ver
[gateway_intelligence.md](gateway_intelligence.md).

## Business Reasoning (AI-023)

Opt-in: avaliação determinística de fatos/regras ERP após Intent/GI.
Ver [business_reasoning.md](business_reasoning.md).

## Tool Framework (AI-028)

Opt-in: disponibiliza capacidades via registry/router/mock — **não** executa
lógica de negócio nem mutações. Ver [tool_framework.md](tool_framework.md).
Business Reasoning decide; Tool Framework apenas oferece ferramentas.

## Persistent Memory (AI-024)

Opt-in: memória operacional in-memory entre Conversation e Context Builder.
Ver [persistent_memory.md](persistent_memory.md). Não altera execução de
workflow; apenas alimenta hints estruturados.

## Extensibilidade

1. Registrar `WorkflowDefinition` no definition registry.
2. Registrar handler no step registry (se kind novo).
3. Registrar operação no business registry (AI-017).
4. Registrar capability no capability registry (AI-018).
5. Registrar command no command registry (AI-019).
6. Resolver frases no intent resolver.

## Limitações

- Sem rollback / filas / persistência / paralelismo / LLM
- Um workflow por turno
- TX/Read nas recipes atuais são stubs de reconhecimento (extensíveis)
- Business ops atuais são stubs locais (sem ERP)
- Sem alteração de `schemaVersion` (continua **12**)


## PLAY Intelligence Foundation (FEATURE-001…018)

Fluxo consolidado da onda PLAY. Ver documentação canônica por feature:

- [commercial_copilot.md](commercial_copilot.md)
- [multimodal_intelligence.md](multimodal_intelligence.md)
- [play_ui_integration.md](play_ui_integration.md)
- [proposal_copilot.md](proposal_copilot.md)
- [event_lifecycle.md](event_lifecycle.md)
- [daily_operations.md](daily_operations.md)
- [event_preparation.md](event_preparation.md)
- [event_brain.md](event_brain.md)
- [play_orchestrator.md](play_orchestrator.md)
- [context_memory.md](context_memory.md)
- [executive_timeline.md](executive_timeline.md)
- [cross_module_insights.md](cross_module_insights.md)
- [play_response_builder.md](play_response_builder.md)
- [play_evidence_explorer.md](play_evidence_explorer.md)
- [play_evidence_link_coverage.md](play_evidence_link_coverage.md)
- [play_turn_integrity.md](play_turn_integrity.md)
- [play_grounded_context_pack.md](play_grounded_context_pack.md)
- [play_decision_brief.md](play_decision_brief.md)
- [play_guided_follow_ups.md](play_guided_follow_ups.md)


FEATURE-018 (Follow-up Continuity) anexa causalidade tipada efêmera após Guided Follow-ups; fora do Planner; sem tools novas (catálogo 225).

FEATURE-019 (Evidence Link Coverage) projeta `toolRes.result.references` em links seguros após Evidence Explorer e antes do Decision Brief; fora do Planner; 016 continua recebendo só o resultado 015; sem tools novas (catálogo 225).

FEATURE-020 (Turn Integrity) valida estruturalmente os artefatos 015–019/016–018 após a continuidade; somente leitura; não repara nem bloqueia reply; fora do Planner; catálogo 225.

FEATURE-021 (Grounded Context Pack) compõe pacote local não confiável após 020; sem transmissão externa; fora do Planner; catálogo 225.

FEATURE-022 (AI Disclosure & Consent) prepara disclosure 1× após 021 com destino injetado; consentimento explícito efêmero; sem provider/transmissão; fora do Planner; catálogo 225.

### FEATURE-023 Consented Request Envelope

Após grant 022, gesto “Preparar solicitação de IA” cria lease+envelope locais sem transmissão.

## FEATURE-024
- [play_model_output_integrity.md](play_model_output_integrity.md) — FEATURE-025 Model Output Integrity Gate

Execução local autorizada consome o grant 022 (`consentConsumed`) e a preparação 023 (`preparationConsumed`) somente no callback de invoke.
