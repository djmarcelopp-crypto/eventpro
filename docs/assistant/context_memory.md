# Context Memory Layer (FEATURE-011)

Memória de contexto **somente da sessão** do PLAY.

Permite manter o assunto da conversa (evento, cliente, proposta, equipe)
e resolver referências curtas como “E a equipe?” **sem** inventar dados.

> **Não** persiste entre sessões · **não** grava perfil · **não** altera ERP.
> **Não** cria tarefas · **Não** executa Safe Actions.
> Sem HTTP / SDK / IA externa / migrations.
> Catálogo permanece **225**.
> `schemaVersion` **12**.

## Domínio

`lib/features/assistant/domain/context_memory/`:

SessionContext · ConversationContext · ContextReference · ContextEntity ·
ContextHistory · ContextResolution · ContextObservation

## Memória

Mantém: evento · cliente · proposta · equipe · assunto · últimos intents ·
últimos módulos.

## Resolution

“E a equipe?” → `Equipe do Evento Alpha: …` quando o slot existir.
Status: Resolved · Ambiguous · Insufficient · None. **Nunca inventa.**

## Expiração

Nova sessão · reset manual (`clearConversation`) · mudança explícita de
assunto (“mudando de assunto”, “limpar contexto”, …).

## Pipeline

Conversation → Intent → **Context Memory** → Planner → Orchestrator → Modules

## UI

Sem nova aba. Painel **Context Memory Debug** com `canContextMemoryDebug`
(default false; on em `localPlayUi(demoFriendly: true)`).

## Observabilidade

`contextCreated` · `contextResolved` · `contextExpired` · `contextCleared`

## Capability

`canContextMemory` default **false** · on em `localPlayUi()`
Factory: `localContextMemory()`

## Distinção

Não confundir com Conversation Memory, Operational Memory ou Persistent
Memory — esta camada é **efêmera e exclusiva da sessão PLAY**.

## Testes

- `assistant_context_memory_test.dart` (15)
- `play_context_memory_widget_test.dart` (15 + 3 cenários)
