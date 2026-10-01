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
  - `OperationalLotAssistantReadAdapter` (`operationalLot`) — CP-5, somente leitura
  - `VehicleAssistantReadAdapter` (`vehicle`) — CP-5, somente leitura
- `*QueryService` por módulo — usa apenas os métodos de **leitura** do repositório; aplica filtros, sort e página

O assistente **não** importa DAO. O adapter depende apenas dos contratos do assistente + serviço do módulo.

`LocalAssistantReadValidator.supportedModules` é o allowlist de módulos aceitos; `LocalAssistantReadCoordinator` é quem traduz o `module` para a capability exigida.

## Capacidades

- `canPlanStructuredQuoteRead` / `canExecuteStructuredQuoteRead` (default `false`)
- `canExecuteStructuredClientRead`, `canExecuteStructuredAgendaRead`, `canExecuteStructuredEquipmentRead`, `canExecuteStructuredContractRead`, `canExecuteStructuredOperationalLotRead`, `canExecuteStructuredVehicleRead` (default `false`)
- Perfis de teste: `AssistantCapabilities.localStructuredQuoteRead()`, `AssistantCapabilities.localStructuredContractRead()`, `AssistantCapabilities.localStructuredOperationalLotRead()`, `AssistantCapabilities.localStructuredVehicleRead()`
- Produção liga tudo em `AssistantCapabilities.localPlayUi()`

### CP-4 — Contratos (somente leitura)

`canExecuteStructuredContractRead` é a **única** flag de contrato. Não existe
contraparte de escrita: o assistente não cria, edita, aprova, cancela nem altera
contrato, então não há flag que alguém possa ligar por engano.

Allowlist de atributos expostos: `number` (público), `status`, datas e
`quoteNumber` (número **público** do orçamento de origem). Nunca saem
`contract.id`, `quoteId`, `filePath`, `templateId` nem `notes`.

### CP-5 — Operações e Logística (somente leitura)

`canExecuteStructuredOperationalLotRead` e `canExecuteStructuredVehicleRead` são
as **únicas** flags desses dois módulos. Não existe contraparte de escrita: o
assistente não cria lote, não avança status operacional, não registra
movimentação, não fecha checklist, não cadastra veículo, não altera status de
frota nem vincula veículo a orçamento. A ausência é estrutural.

| Peça | Papel |
|------|-------|
| `OperationalLotQueryService` | Leitura pura sobre `OperationalLotRepository` (`listAll` / `findById` / `findByNumber` / `listByQuoteId`). Nunca chama `insert`/`update`/`delete`/`createLot`. Teto de varredura `maxScan = 500`. |
| `VehicleQueryService` | Leitura pura sobre `VehicleRepository` (`listAll` / `findById`). Nunca chama `insert`/`update`/`delete`. Teto de varredura `maxScan = 500`. |
| `OperationalLotAssistantReadAdapter` | Traduz a `AssistantReadQuery` genérica para o módulo `operationalLot`. |
| `VehicleAssistantReadAdapter` | Traduz a `AssistantReadQuery` genérica para o módulo `vehicle`. |
| `PlayQueryPlanner` | Roteia `lote`/`lotes`/`operação`/`LOT-` para `PlayModule.operationalLot` e `veículo`/`frota`/`transporte`/`frete`/`logística`/placa com forma `ABC-1234` para `PlayModule.vehicle`. |
| `AssistantIntentType.operationalLotRead` / `vehicleRead` | Intenções determinísticas de leitura. Não existe contraparte de escrita. |

Filtros aceitos:

- `operationalLot`: `number` (`eq` para `LOT-AAAA-NNNN`, `contains` para
  fragmento), `status` (`eq` / `in` com os nomes canônicos do ciclo operacional)
  e `quoteId` (`eq`, uso interno — nunca ecoado).
- `vehicle`: `status` (`eq` / `in`: `available`, `maintenance`, `unavailable`,
  `inactive`) e `plate`/`name` (`contains`, busca sobre placa e descrição).

Status desconhecido nunca amplia a busca em silêncio: vira `warning` em
`AssistantReadMetadata`. O status chega ao planner já como **nome canônico do
enum**, sem passar pelo léxico de status centrado em orçamento.

### CP-6 — vocabulário de status consistente em planos compostos

O planner C3 é capaz de compor vários passos num único plano (`agenda` →
`quote` → `client` → `equipment` → `contract` → `operationalLot` → `vehicle`,
na ordem de `priority`). Numa pergunta composta — *"quais contratos e orçamentos
estão recusados?"* — cada passo precisa interpretar a **mesma** palavra de
status, senão um módulo filtra e o outro devolve a lista inteira.

Regras que passaram a valer (todas verificadas em teste):

- **Plural de disponibilidade.** `disponiveis` não contém `disponivel`, então o
  plural é casado explicitamente na frota — sem isso *"quais veículos estão
  disponíveis?"* produzia um passo **sem filtro** e a resposta listava a frota
  inteira, manutenção incluída.
- **`inativo` contém `ativo`.** O ramo terminal é casado antes do genérico, em
  todos os módulos. Em lotes — que não têm status `inactive` — *"lotes
  inativos"* retorna exatamente o complemento do conjunto ativo
  (`finalized,cancelled`), isto é, o que o próprio domínio chama de `isLocked`.
- **Terminais de orçamento.** `recusados` → `rejected`, `cancelados` →
  `cancelled`, `rascunho` → `draft` e `em aberto` → `draft,sent` passaram a
  aplicar filtro. Antes, *"quais orçamentos foram recusados?"* devolvia a lista
  completa, incluindo aprovados.
- **Nenhum valor de domínio atravessa módulos.** Um plano composto nunca injeta
  em contratos o status `rejected`, que só existe em orçamentos: o passo de
  contrato fica sem filtro inventado em vez de receber um valor de outro
  domínio.

Fora de escopo (exige definição de produto): *"orçamentos ativos"*. O domínio de
orçamento não define "ativo" (não há `QuoteStatus.isActive`, ao contrário de
`ContractStatus`), então o termo permanece sem filtro e nenhum critério foi
inventado.

Allowlist de atributos expostos:

- Lote: `number` (público), `status`, `statusLabel`, `eventName`, `clientName`,
  `eventDate`, `eventEndDate`, `venueName`. Nunca saem `quoteId`,
  `responsibleTeamMemberId` nem `notes`.
- Veículo: `plate`, `type`, `status`, `payloadCapacityKg`, `volumeCapacityM3`.
  Nunca saem `vehicleTypeId` nem `observations`.

## Metadata

`AssistantReadMetadata`: timestamp, source, appliedFilters, pagination, executionTimeMs, totalMatched, warnings.

## Limitações atuais

- Sem `findByNumber` / `findByStatus` no repositório → `listAll` + filtro in-memory, com `maxScan` (500) e paginação obrigatória.
- Varredura completa do repositório pode carregar mais linhas do que a página retornada (documentado; sem migração).
- Financeiro, faturamento e equipe **fora de escopo**.
- Contratos, operações (lotes) e logística (frota): leitura apenas. Escrita continua exclusiva da UI do módulo.

## Futura expansão

Novos adapters (`financial`, `invoice`, …) implementam `AssistantReadAdapter`, entram em `LocalAssistantReadValidator.supportedModules` e registram-se no gateway, sem alterar os contratos genéricos.
