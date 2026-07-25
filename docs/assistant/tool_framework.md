# Assistente EventPRO — Tool Calling Framework (AI-028)

Infraestrutura para o Assistente **invocar ferramentas** do EventPRO de forma
segura, auditável e desacoplada.

> Nesta sprint: **somente contratos**, registry, router e mock executor.
> Nenhuma ferramenta executa operações reais (sem DB, HTTP, APIs).

**Tool Framework não executa lógica de negócio.**
**Business Reasoning decide.**
**Tool Framework apenas disponibiliza capacidades.**

## Fluxo

```
Business Reasoning (AI-023)
        ↓
Tool Framework (AI-028)   ← opt-in
        ↓
Execution Plan
```

Flag `canUseToolFramework = false`: nenhuma alteração.

## Contratos

`lib/features/assistant/domain/tools/`

- Tool / Id / Category / Capability / Metadata / Parameter / Result / Error / Reference / Execution
- Request / Response / ExecutionContext / ExecutionStatus / ExecutionMetadata
- Security: Permission / Policy / Scope / Risk
- Observability: Execution + Observer (sem logger)

## Port

`AssistantToolPort` — `execute` · `validate` · `supports` · `describe` · `health`

## Registry / Router

- `LocalAssistantToolRegistry` — register / find / findByCapability / list / defaultTools
- `LocalAssistantToolRouter` — capability / categoria / prioridade / contexto / risco

## Mock tools

`LocalMockToolExecutor`: findCustomer, findEvent, findQuote, findContract,
findSupplier, createReminder, openWorkflow — respostas determinísticas,
**sem alterar estado**.

## Integração

Opt-in: `canUseToolFramework` / `localToolFramework()`.

## Compatibilidade

- AI-014…AI-027 preservados
- `schemaVersion` 12
- Sem migrations / HTTP / SDKs

> PLAY Intelligence Foundation (FEATURE-001…018) reusa tools existentes — **catálogo 225**.

## PLAY Guided Follow-ups (FEATURE-017)

Não adiciona tools ao catálogo (permanece **225**). Fora do Planner / `PlayModuleId`. Não executa tools; apenas sugere perguntas de catálogo.

## PLAY Follow-up Continuity (FEATURE-018)

Não adiciona tools ao catálogo (permanece **225**). Fora do Planner / `PlayModuleId`. Não executa tools; apenas anexa causalidade tipada efêmera ao envio.

## PLAY Evidence Link Coverage (FEATURE-019)

Não adiciona tools ao catálogo (permanece **225**). Fora do Planner / `PlayModuleId`. Consome somente `AssistantToolResult.references` já emitidas; não cria tools nem altera o executor.

## PLAY Turn Integrity (FEATURE-020)

Pós-pipeline estrutural (após Follow-up Continuity). Consome resultados tipados
015/019/016/017/018; não adiciona tools; catálogo permanece **225**.
Somente leitura; `relatedArtifactKey` opaco; fora do Planner.

## PLAY Grounded Context Pack (FEATURE-021)

Pós–Turn Integrity. Pacote grounded local; sem tools novas; catálogo **225**.
Sem HTTP/SDK/LLM; `externalTransmissionAllowed=false`.
