# Proposal Copilot (FEATURE-004)

Primeiro fluxo completo de **negócio** do PLAY para elaboração de proposta.

> **NÃO** cria orçamento automaticamente.
> **NÃO** envia proposta · **NÃO** aprova proposta.
> **NÃO** altera ERP · **NÃO** cria contrato · **NÃO** dispara Safe Action.
> Apenas organiza informações, pendências, riscos, oportunidades e perguntas.
> Sem HTTP / SDK / IA externa / OCR / STT / migrations.
> Catálogo permanece **225** (reusa tools comerciais existentes).
> `schemaVersion` **12**.

## Domínio

Arquivos em `lib/features/assistant/domain/proposal/`:

| Modelo | Papel |
|--------|-------|
| `ProposalContext` | Cliente, evento, local, data, horário, estrutura, energia… |
| `ProposalStage` | NEW_LEAD → … → READY_FOR_PROPOSAL → … → CLOSED |
| `ProposalChecklist` / status | CONFIRMED · UNCONFIRMED · UNKNOWN |
| `ProposalPendingItem` | Pendências sem inventar valores |
| `ProposalRisk` / `ProposalOpportunity` | Com motivo/justificativa |
| `ProposalSuggestion` | Perguntas inteligentes |
| `ProposalReadiness` | Score 0–100 |
| `ProposalSummary` / `ProposalSnapshot` | Consolidação read-only |

## Engine / Facade

- `LocalProposalCopilotEngine` — summary, checklist, pending, risks, opportunities, suggestions, readiness
- `LocalProposalFacade` — pode **ler** Commercial / Operational / Multimodal; **nunca escreve**

## Capability

`canProposalCopilot` — default **false**
Factories: `localProposalCopilot()` · habilitado em `localPlayUi()`

## Pipeline PLAY

Frases como “Posso enviar a proposta?”, “Falta alguma informação?”, “Quais riscos…”
passam por Classifier → Tool mock (comercial existente) → Proposal Facade → UI.

## UI

Aba **Proposal Copilot** no shell + painel no workspace PLAY:
Readiness · Checklist · Pendências · Riscos · Oportunidades · Perguntas · Resumo.

## Observabilidade

Counters: `proposalOpened` · `proposalGenerated` · `readinessCalculated` ·
`checklistsViewed` · `suggestionsViewed` — sem conteúdo de mensagens.

## Testes

- `test/.../assistant_proposal_copilot_test.dart` (15)
- `test/.../play/play_proposal_copilot_widget_test.dart` (15 + 2 cenários)

## Limitações

Sem criação/envio de proposta · sem precificação automática · sem escrita ERP.
