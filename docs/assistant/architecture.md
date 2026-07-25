
## FEATURE-024 — Authorized Local Model Execution

Camada de execução local autorizada após 022/023. Somente `LocalMockProvider`.
Sem registry/selector/fallback. Domínio em `play_authorized_local_model_execution/`.
# Assistente EventPRO — Arquitetura

Documentação mínima da fronteira do assistente (EPIC-001…005). Escopo restrito ao feature `lib/features/assistant/**` (adapters hexagonais podem viver no módulo ERP dono do recurso).

## Pipeline

Ordem **real** em `LocalAssistantOrchestrator.handle()` (AR-002):

```
Request
  → [opt] Multimodal Input Pipeline (AI-020)
  → [opt] Vision Engine (AI-026) — fatos estruturados (sem decisões)
  → [opt] Voice Engine (AI-027) — fatos de áudio (sem STT/TTS real)
  → [opt] Context Engine (AI-021) + [opt] Persistent Memory (AI-024)
  → effectiveRequest  (única instância lógica daqui em diante)
  → Parser
  → [opt] Gateway Intelligence (AI-022) — entity candidates → hints
  → Intent
  → [opt] Business Reasoning (AI-023) — regras ERP → decision/suggestions
  → [opt] Tool Framework (AI-028) — mock tools (sem side effects reais)
  → [opt] Model Provider (AI-025) — abstração + mock local (sem vendor)
  → Drafts → ResponseBuilder
  → Execution Planner → Module Consultant → Dispatcher
  → WriteIntentFactory (prepare)
  → Workflow Engine (AI-016…019)
       → ExecutionPlan → Workflow (+ planner metadata no context)
       → Step Registry → Business Bridge → Gateway
  → Transaction Execution (AI-014) — Create Quote Draft
  → Safe Confirmation (AI-013)
  → Audit Query (AI-015)
  → Smart Action (AI-012)
  → Insight (AI-011)
  → Conversation AI-010 + Read (AI-009)
  → AssistantResponse
```

`effectiveRequest` é a única fonte consumida por specialty paths (AR-002 / C1).
Identidade conversacional: `AssistantTurnIdentity` (sessionId / conversationId /
correlationId) — AR-002 / C2–C3.

Pipelines posteriores são pulados quando um anterior já atendeu o turno
(workflow → transaction execution → confirmation → audit → action → insight → conversation/read).

Ver também:

- [controlled-execution.md](controlled-execution.md)
- [module-integration.md](module-integration.md)
- [write-pipeline.md](write-pipeline.md)
- [write-integration.md](write-integration.md)
- [idempotency.md](idempotency.md)
- [observability.md](observability.md)
- [structured-reads.md](structured-reads.md)
- [conversational-reads.md](conversational-reads.md)
- [conversation-context.md](conversation-context.md)
- [insights.md](insights.md)
- [actions.md](actions.md)
- [confirmation.md](confirmation.md)
- [execution.md](execution.md)
- [audit.md](audit.md)
- [workflow.md](workflow.md)
- [business_workflows.md](business_workflows.md)
- [business_capabilities.md](business_capabilities.md)
- [business_commands.md](business_commands.md)
- [multimodal_inputs.md](multimodal_inputs.md)
- [context_engine.md](context_engine.md)
- [gateway_intelligence.md](gateway_intelligence.md)
- [business_reasoning.md](business_reasoning.md)
- [persistent_memory.md](persistent_memory.md)
- [model_provider.md](model_provider.md)
- [vision_engine.md](vision_engine.md)
- [voice_engine.md](voice_engine.md)
- [tool_framework.md](tool_framework.md)
- [assistant.md](assistant.md)

O assistente **não** importa DAOs/Drift. Adapters vivem no módulo ERP e dependem dos contratos do assistente.

## Camadas

| Camada | Responsabilidade |
|--------|------------------|
| Models | DTOs (… audit, workflow) |
| Domain contracts | … Audit, Workflow |
| Services | Implementações locais determinísticas |
| Adapters | In-memory / Quote write / Quote read / Quote insight / Local action |

## Sprints

| Sprint | Escopo |
|--------|--------|
| AI-003 | Leituras fixture via Module Consultant |
| AI-004 | Controlled execution + step confirmation gate |
| AI-005…007 | Write hardening; única mutação = create quote draft |
| AI-008…010 | Structured / conversational reads + conversation context |
| AI-011 | Quote insights engine |
| AI-012 | Smart action engine (navegação) |
| AI-013 | Safe confirmation engine — sessão/preview/confirm/cancel/expire (sem escrita) |
| AI-014 | Transaction execution engine — confirmação → Create Quote Draft |
| AI-015 | Transaction audit trail — append-only in-memory |
| AI-016 | Workflow engine — composição determinística de pipelines |
| AI-017 | Business workflow integration — bridge/registry/gateway + entity refs |
| AI-018 | Business capability engine — registry/resolver + planner integration |
| AI-019 | **Business command engine** — registry/resolver + planner integration |
| AI-020 | **Multimodal input engine** — contracts/normalizer/pipeline (sem OCR/STT) |
| AI-021 | **Context engine** — conversation memory + execution context (sem LLM/Drift) |
| AR-002 | **Stabilization** — effectiveRequest, TurnIdentity, plan metadata, DIP ports |
| AI-022 | **Gateway intelligence** — entity discovery via gateway composition (sem LLM/HTTP) |
| AI-023 | **Business reasoning** — deterministic ERP rules / explainability (sem LLM/NLP) |
| AI-024 | **Persistent memory** — operational in-memory memory + policies (sem vector/LLM) |
| AI-025 | **Model provider abstraction** — port/registry/mock (sem OpenAI/Gemini/Claude/HTTP) |
| AI-026 | **Vision engine** — structured visual facts + mock (sem OCR/vendors/HTTP) |
| AI-027 | **Voice engine** — structured audio facts + mock (sem STT/TTS/vendors/HTTP) |
| AI-028 | **Tool calling framework** — registry/router/mock tools (sem side effects) |

Production write continua **default deny**. AI-016…019 não duplicam pipelines
nem regras de módulo; commands/capabilities são declarativos e o Gateway só entra na execução.
AI-020 adiciona intake multimodal opt-in sem motores reais de mídia.
AI-021 adiciona contexto conversacional in-memory opt-in, sem memória permanente.
AR-002 estabiliza wiring do orchestrator sem novas funcionalidades.
AI-022 adiciona descoberta de entidades opt-in sobre gateways locais.
AI-023 adiciona raciocínio de regras de negócio opt-in e explicável.
AI-024 adiciona memória operacional in-memory opt-in (não é memória de modelo).
AI-025 adiciona abstração de providers + mock local (sem vendors / HTTP / SDKs).
AI-026 adiciona Vision Engine opt-in (fatos estruturados; Business Reasoning decide).
AI-027 adiciona Voice Engine opt-in (fatos de áudio; Business Reasoning interpreta).
AI-028 adiciona Tool Framework opt-in (capacidades mock; Business Reasoning decide).

## Defaults

- `localDefaults()` → sem executores
- `localReadIntegration()` → client/agenda in-memory
- `localStructuredQuoteRead()` / `localQuoteInsights()` / `localSmartActions()` /
  `localSafeConfirmation()` / `localTransactionExecution()` /
  `localAuditTrail()` / `localWorkflow()` / `localBusinessWorkflow()` → opt-in progressivo
- `localPersistentMemory()` → Context Engine + Persistent Memory (AI-024)
- `localModelProvider()` → Model Provider mock (AI-025)
- `localVisionEngine()` → Vision Engine mock (AI-026)
- `localVoiceEngine()` → Voice Engine mock (AI-027)
- `localToolFramework()` → Tool Framework mock (AI-028)

## Dependência

Módulos ERP dependem dos contratos do assistente (ports), nunca o inverso para DAOs concretos.


## PLAY Intelligence Foundation (FEATURE-001…018)

Camada cognitiva local do PLAY (somente leitura / composição), pós Tool Framework (AI-028):

```
Classifier → Tools(mock) → module facades
  → [opt] Session Orchestrator (FEATURE-010)
  → [opt] Context Memory (FEATURE-011)
  → [opt] Executive Timeline (FEATURE-012)
  → [opt] Cross Module Insights (FEATURE-013)
  → [opt] PLAY Response Builder (FEATURE-014) — post-handoff; not a PlayModuleId
  → [opt] PLAY Evidence Explorer (FEATURE-015) — post-blueprint; not a PlayModuleId
  → [opt] PLAY Evidence Link Coverage (FEATURE-019) — post-015 / pre-016; not a PlayModuleId
  → [opt] PLAY Decision Brief (FEATURE-016) — post-evidence; not a PlayModuleId
  → [opt] PLAY Guided Follow-ups (FEATURE-017) — post-brief; not a PlayModuleId
  → [opt] PLAY Follow-up Continuity (FEATURE-018) — post-017; not a PlayModuleId
  → [opt] PLAY Turn Integrity (FEATURE-020) — post-018; not a PlayModuleId
  → [opt] PLAY Grounded Context Pack (FEATURE-021) — post-020; not a PlayModuleId
  → [opt] PLAY AI Disclosure & Consent (FEATURE-022) — post-021; not a PlayModuleId
  → [opt] PLAY Consented Request Envelope (FEATURE-023) — post-022 gesture; not a PlayModuleId
  → apresentação PLAY (FEATURE-003)
```

| Feature | Papel |
|---------|-------|
| FEATURE-001 | Commercial Copilot |
| FEATURE-002 | Multimodal Intelligence (textual) |
| FEATURE-003 | PLAY UI Integration |
| FEATURE-004 | Proposal Copilot |
| FEATURE-005 | Event Lifecycle |
| FEATURE-006 | Daily Operations |
| FEATURE-008 | Event Preparation |
| FEATURE-009 | Event Brain |
| FEATURE-010 | Session Orchestrator |
| FEATURE-011 | Context Memory |
| FEATURE-012 | Executive Timeline |
| FEATURE-013 | Cross Module Insights |
| FEATURE-014 | PLAY Response Builder |
| FEATURE-015 | PLAY Evidence Explorer |
| FEATURE-016 | PLAY Decision Brief |
| FEATURE-017 | PLAY Guided Follow-ups |
| FEATURE-018 | PLAY Follow-up Continuity |
| FEATURE-019 | PLAY Evidence Link Coverage |
| FEATURE-020 | PLAY Turn Integrity |
| FEATURE-021 | PLAY Grounded Context Pack |
| FEATURE-022 | PLAY AI Disclosure & Consent Gate |
| FEATURE-023 | PLAY Consented Request Envelope |

Factories: `localPlayUi()`, `localCommercialCopilot()`, `localMultimodalIntelligence()`,
`localProposalCopilot()`, `localEventLifecycle()`, `localDailyOperations()`,
`localEventPreparation()`, `localEventBrain()`, `localPlayOrchestrator()`,
`localContextMemory()`, `localExecutiveTimeline()`, `localCrossModuleInsights()`,
`localPlayResponseBuilder()`, `localPlayEvidenceExplorer()`, `localPlayEvidenceLinkCoverage()`, `localPlayDecisionBrief()`, `localPlayGuidedFollowUps()`, `localPlayFollowUpContinuity()`, `localPlayTurnIntegrity()`, `localPlayGroundedContextPack()`, `localPlayAiConsent()`, `localPlayConsentedRequestEnvelope()`.

Catálogo permanece **225**. Schema **12**. Sem HTTP/SDK/IA externa. Inclui FEATURE-019–023 (Evidence Link Coverage, Turn Integrity, Grounded Context Pack, AI Disclosure & Consent, Consented Request Envelope).
