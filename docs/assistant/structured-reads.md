# Structured ERP Reads (AI-008)

## Objetivo

Consultas estruturadas ao ERP via contratos genéricos de leitura.

**Somente READ.** AI-008 não adiciona escrita, confirmação, policies de production nem comandos.

## Fluxo

```
AssistantReadQuery
  → Validation (LocalAssistantReadValidator)
  → AssistantReadGateway
  → QuoteAssistantReadAdapter
  → QuoteQueryService
  → QuoteRepository
  → AssistantReadResult (+ AssistantReadMetadata)
  → AssistantResponse.readResult
```

`moduleResults` (AI-003) permanece intacto e ortogonal a `readResult`.

## Query object

`AssistantReadQuery` descreve:

| Campo | Papel |
|-------|--------|
| `module` | chave lógica (`quote`) |
| `filters` | field/operator/value genéricos |
| `projection` | campos lógicos desejados |
| `sorting` | ordenação genérica |
| `pagination` | obrigatória (`limit` ≤ 50) |
| `requiredCapabilities` | declaração tipada |

Não existem helpers `findById` / `findByStatus` nos contratos — o **adapter** interpreta os filtros.

## Gateway e adapter

- `AssistantReadGateway` / `LocalAssistantReadGateway` — despacha por `module`
- Adapters, um por módulo, todos implementando `AssistantReadAdapter`:
  - `QuoteAssistantReadAdapter` (`quote`)
  - `ClientAssistantReadAdapter` (`client`)
  - `AgendaAssistantReadAdapter` (`agenda`)
  - `EquipmentAssistantReadAdapter` (`equipment`) — C5.11
  - `ContractAssistantReadAdapter` (`contract`) — CP-4, somente leitura
- `*QueryService` por módulo — usa apenas os métodos de **leitura** do repositório; aplica filtros, sort e página

O assistente **não** importa DAO. O adapter depende apenas dos contratos do assistente + serviço do módulo.

`LocalAssistantReadValidator.supportedModules` é o allowlist de módulos aceitos; `LocalAssistantReadCoordinator` é quem traduz o `module` para a capability exigida.

## Capacidades

- `canPlanStructuredQuoteRead` / `canExecuteStructuredQuoteRead` (default `false`)
- `canExecuteStructuredClientRead`, `canExecuteStructuredAgendaRead`, `canExecuteStructuredEquipmentRead`, `canExecuteStructuredContractRead` (default `false`)
- Perfis de teste: `AssistantCapabilities.localStructuredQuoteRead()`, `AssistantCapabilities.localStructuredContractRead()`
- Produção liga tudo em `AssistantCapabilities.localPlayUi()`

### CP-4 — Contratos (somente leitura)

`canExecuteStructuredContractRead` é a **única** flag de contrato. Não existe
contraparte de escrita: o assistente não cria, edita, aprova, cancela nem altera
contrato, então não há flag que alguém possa ligar por engano.

Allowlist de atributos expostos: `number` (público), `status`, datas e
`quoteNumber` (número **público** do orçamento de origem). Nunca saem
`contract.id`, `quoteId`, `filePath`, `templateId` nem `notes`.

## Metadata

`AssistantReadMetadata`: timestamp, source, appliedFilters, pagination, executionTimeMs, totalMatched, warnings.

## Limitações atuais

- Sem `findByNumber` / `findByStatus` no repositório → `listAll` + filtro in-memory, com `maxScan` (500) e paginação obrigatória.
- Varredura completa do repositório pode carregar mais linhas do que a página retornada (documentado; sem migração).
- Financeiro, faturamento, operações, logística e equipe **fora de escopo**.
- Contratos: leitura apenas. Escrita continua exclusiva da UI do módulo.

## Futura expansão

Novos adapters (`financial`, `invoice`, …) implementam `AssistantReadAdapter`, entram em `LocalAssistantReadValidator.supportedModules` e registram-se no gateway, sem alterar os contratos genéricos.
