# Assistente OPPERAI — Visão geral

Documentação de índice do feature `lib/features/assistant/**`.

O Assistente é um pipeline determinístico de interpretação e execução
controlada sobre o ERP OPPERAI. Produção write permanece **default deny**.

## Princípios

- Dependência de **domínio / ports**, nunca de vendors externos
- Opt-in progressivo via `AssistantCapabilities`
- Sem LLM/STT/TTS/OCR real nesta fase (abstrações + mocks locais)
- Tool Framework (AI-028) **não** executa lógica de negócio
- `schemaVersion` atual: **12** (sem migrations nestes sprints)

## Pipeline (resumo)

```
Request
  → [opt] Multimodal (AI-020)
  → [opt] Vision (AI-026)
  → [opt] Voice (AI-027)
  → [opt] Context Engine (AI-021) + Persistent Memory (AI-024)
  → Parser
  → [opt] Gateway Intelligence (AI-022)
  → Intent
  → [opt] Business Reasoning (AI-023)
  → [opt] Tool Framework (AI-028)
  → [opt] Model Provider (AI-025)
  → Drafts / Planner / Workflow / TX / Confirmation / Audit / …
  → AssistantResponse
```

## Documentos

| Doc | Tema |
|-----|------|
| [architecture.md](architecture.md) | Pipeline e camadas |
| [tool_framework.md](tool_framework.md) | Tool Calling Framework (AI-028) |
| [voice_engine.md](voice_engine.md) | Voice Engine (AI-027) |
| [vision_engine.md](vision_engine.md) | Vision Engine (AI-026) |
| [model_provider.md](model_provider.md) | Abstração de providers (AI-025) |
| [persistent_memory.md](persistent_memory.md) | Memória operacional (AI-024) |
| [business_reasoning.md](business_reasoning.md) | Regras ERP (AI-023) |
| [gateway_intelligence.md](gateway_intelligence.md) | Descoberta de entidades (AI-022) |
| [context_engine.md](context_engine.md) | Contexto conversacional (AI-021) |
| [workflow.md](workflow.md) | Workflow engine |
| [controlled-execution.md](controlled-execution.md) | Execução controlada |

## Capabilities opt-in (exemplos)

- `localContextEngine()` / `localPersistentMemory()`
- `localGatewayIntelligence()` / `localBusinessReasoning()`
- `localModelProvider()` — mock local apenas
- `localVisionEngine()` — fatos visuais estruturados (mock)
- `localVoiceEngine()` — fatos de áudio estruturados (mock)
- `localToolFramework()` — ferramentas mock (sem side effects)


## PLAY Intelligence Foundation (FEATURE-001…015)

- Commercial Copilot (FEATURE-001)
- Multimodal Intelligence (FEATURE-002)
- PLAY UI Integration (FEATURE-003)
- Proposal Copilot (FEATURE-004)
- Event Lifecycle (FEATURE-005)
- Daily Operations (FEATURE-006)
- Event Preparation (FEATURE-008)
- Event Brain (FEATURE-009)
- PLAY Session Orchestrator (FEATURE-010)
- Context Memory Layer (FEATURE-011)
- Executive Timeline (FEATURE-012)
- Cross Module Insights (FEATURE-013)
- PLAY Response Builder (FEATURE-014)
- PLAY Evidence Explorer (FEATURE-015)
- PLAY Decision Brief (FEATURE-016)
- PLAY Guided Follow-ups (FEATURE-017)
- PLAY Follow-up Continuity (FEATURE-018)
- PLAY Evidence Link Coverage (FEATURE-019)
- PLAY Turn Integrity (FEATURE-020)
- PLAY Grounded Context Pack (FEATURE-021)
- PLAY AI Disclosure & Consent (FEATURE-022)
- PLAY Consented Request Envelope (FEATURE-023)

## PLAY — FASE CONVERSACIONAL

Camada de linguagem do DJ PRO AI: turnos sociais, apresentação única por
conversa, limitações internas silenciosas e fraseado natural. Documento:
[play_conversational_layer.md](play_conversational_layer.md). Sem schema,
tools ou providers novos.

Documentação canônica em `docs/assistant/` (arquivos `*_copilot.md`, `play_*.md`,
`event_*.md`, `context_memory.md`, `executive_timeline.md`, `cross_module_insights.md`,
`play_response_builder.md`, `play_evidence_explorer.md`, `play_decision_brief.md`, `play_guided_follow_ups.md`, `play_follow_up_continuity.md`, `play_evidence_link_coverage.md`, `play_turn_integrity.md`, `play_grounded_context_pack.md`, `play_ai_disclosure_consent.md`, `play_consented_request_envelope.md`).


## PLAY AI Disclosure & Consent (FEATURE-022)

Gate local pós-021: disclosure estrutural + consentimento efêmero para um único uso futuro. Sem transmissão/provider. Catálogo 225. Schema 12.

## PLAY Consented Request Envelope (FEATURE-023)

Após grant 022, gesto explícito prepara lease+envelope em memória. Sem pipeline, provider, HTTP/SDK ou consumo de `remainingUses`. Catálogo 225. Schema 12.

## PLAY Authorized Local Model Execution (FEATURE-024)

Execução local autorizada consome o grant 022 (`consentConsumed`) e a preparação 023
(`preparationConsumed`) somente no callback de invoke. Documento:
[play_authorized_local_model_execution.md](play_authorized_local_model_execution.md).

## PLAY Model Output Integrity Gate (FEATURE-025)

Gate estrutural determinístico revisado após os terminais da 024; nunca reescreve a saída da
024. Documento: [play_model_output_integrity.md](play_model_output_integrity.md).
