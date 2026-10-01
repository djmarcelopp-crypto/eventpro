# Regras de Negócio — Lotes Operacionais (PLAY / Operações dos Eventos)

> **Escopo deste documento:** descrever **o que já está implementado** no módulo de Lotes Operacionais
> (`lib/features/operations/`). Não antecipa funcionalidades futuras nem define decisões pendentes.
> Última revisão: 2026-09-23 (rodada de hardening).

---

## 1. Conceito

O **Lote Operacional** é a fotografia operacional de um orçamento/evento aprovado. Ele responde
"o que precisa sair do galpão, com quem, em qual veículo, e o que voltou?".

Princípio central: **o orçamento é a fonte de verdade; o lote nunca muta o orçamento.**
O lote copia (snapshot) o cabeçalho, os equipamentos, a equipe e os veículos no momento da criação.

Entidade raiz: `OperationalLot` (`lib/features/operations/models/operational_lot.dart`).

---

## 2. Elegibilidade e criação

| Regra | Detalhe |
|---|---|
| Orçamento elegível | **Somente `QuoteStatus.approved`** (`OperationalLotService.createFromQuote`). |
| Lote ativo duplicado | Um orçamento **não** pode ter dois lotes ativos. Finalizado/cancelado não bloqueia novo lote. |
| Número | `LOT-YYYY-NNNN`, atribuído **atomicamente dentro da transação** de criação. O número recebido é apenas placeholder. |
| Ano da numeração | `quote.eventSnapshot.date.year`, com fallback para o ano corrente. |
| Data do evento | Lotes podem ser criados para eventos **passados** — a validação de `eventDate` é deliberadamente omitida no lote (regra aprovada pelo PO). |
| Evento multi-dia | `eventEndDate` (v35) é copiado de `quote.eventSnapshot.endDate`. `null` = evento de um único dia (todo lote anterior à v35) e a exibição continua mostrando **uma** data. Quando preenchido, lote e checklist exibem a faixa (ex.: `07/11/2026 a 08/11/2026`). Um `endDate` no mesmo dia civil do início também colapsa para data única. |
| Atomicidade | Contrato de criação grava lote + itens + equipe + veículos + checklist numa **única transação** (rollback total em falha). |
| Status inicial | Sempre `planned`. |

### Snapshot de cabeçalho
`eventName`, `clientName`, `eventDate`, `eventEndDate`, `venueName` são copiados do orçamento e **não**
acompanham alterações posteriores do orçamento.

### Exibição da data do evento
`OperationalLotDateFormatter` é o **único** ponto que monta o texto da data no módulo (tela de criação,
detalhe, lista e checklist PDF). Ele imprime a faixa apenas quando a data final cai em dia civil
estritamente posterior à inicial — a mesma decisão conservadora de
`QuoteEventSnapshot.endCivilDate`, para que lote e orçamento nunca discordem sobre o mesmo evento.

### Checklist híbrido
Gerado automaticamente na criação (`LotChecklistGenerator`) conforme o perfil do lote
(tem equipamentos? tem equipe? tem veículos?). Os IDs gerados são re-chaveados para não colidir entre lotes.

---

## 3. Estados (`OperationalLotStatus`)

`planned` → `preparing` → `ready` → `inOperation` → `returning` → `review` → `finalized`
mais `cancelled`.

| Estado | Rótulo | Significado |
|---|---|---|
| `planned` | Planejado | Lote criado, nada executado. |
| `preparing` | Em preparação | Equipe separando/conferindo. |
| `ready` | Pronto | Separado e conferido, liberado para saída. |
| `inOperation` | Em operação | Saída registrada; evento em andamento. |
| `returning` | Em retorno | Material voltando. |
| `review` | Conferência de retorno | Conferência de retorno em andamento. |
| `finalized` | Finalizado | Terminal, somente leitura. |
| `cancelled` | Cancelado | Terminal, somente leitura. |

**Regras da matriz** (`OperationalLotStatusTransitions` — fonte única de verdade):

- Fluxo **forward-only**: `wouldRegress` rejeita qualquer alvo anterior ao estado atual.
- Transição para o mesmo estado é rejeitada.
- **Cancelamento permitido apenas em `planned` e `preparing`.** Após a saída, não há cancelamento.
- `finalized` e `cancelled` são terminais — nenhuma transição sai deles.
- `isLocked` (finalizado ou cancelado) ⇒ `isOperable == false`.

---

## 4. Quantidades operacionais (`LotEquipmentItem`)

Cada linha referencia um `Equipment` do estoque (**RESTRICT** — sem duplicar inventário) e guarda
`equipmentName` + `plannedQuantity` congelados do orçamento.

Quatro quantidades são preenchidas pela equipe durante o fluxo:
`separatedQuantity`, `checkedQuantity`, `departureQuantity`, `returnQuantity`.

### Invariantes (validadas a cada operação)

```
separated  <= planned
checked    <= separated
departure  <= checked
return     <= departure
todas      >= 0
```

Cada operação **define** o valor do seu campo e revalida a linha inteira
(`LotEquipmentItemService` + `LotEquipmentItemValidator`).

### Indicadores derivados
- `hasSeparationShortage` — separado < planejado
- `isFullySeparated` / `isFullyChecked` — separado/conferido ≥ planejado
- `hasReturnDiscrepancy` — retorno < saída
- `hasFinalShortage` — retorno < planejado

### Regra de fechamento
Lote finalizado ou cancelado **rejeita qualquer alteração** de quantidade ou checklist
(`LotEquipmentItemOperationStatus.lotClosed` / `LotChecklistOperationStatus.lotClosed`).
A UI reflete esse estado com controle desabilitado e aviso "somente leitura".

---

## 5. Movimentações (`LotMovement` / `LotMovementKind`)

Tipos: `departure` (Saída), `arrival` (Chegada), `returning` (Retorno).

Cada movimento registra `occurredAt`, veículo (`lotVehicleId`, opcional) e responsável (opcional).
Não existe data futura. Um lote pode ter múltiplos veículos, portanto cada movimento identifica
qual veículo o executou.

**Importante:** movimentos **não** mudam o status sozinhos, e `arrival` **não** cria estado novo —
o lote permanece `inOperation` durante a operação no local. Complementar ao status, não substituto.

---

## 6. Checkpoints logísticos (`LotCheckpoint`) — implementado, sem UI

Ciclo de 9 etapas (`LotCheckpointTransitions`, ordem linear forward-only):

```
separation → conference → loading → inTransit → delivery → checkpoint
→ returning → devolution → finalization
```

- Apenas `checkpoint` pode repetir. `finalization` é terminal.
- `pending` registra a etapa corrente **sem** desbloquear a próxima.
- O estado logístico (`OperationalLotLogisticsState`) é **derivado** das checkpoints e **nunca persistido**.

**Estado atual:** este subsistema está persistido e testado, mas **não possui interface**.
Ele **não** altera o status do lote e **não** é sincronizado com a matriz de status.

> A relação entre status do lote e checkpoints é uma **decisão de arquitetura pendente**
> (não resolvida nesta etapa). Nenhuma regra de negócio deve ser assumida a partir do código
> enquanto essa decisão não for tomada.

---

## 7. Equipe e veículos (snapshot)

- `LotTeamMember` — snapshot de `name`, `roleName`, `dailyRate` e `professionalRating`,
  referenciando `TeamMembers` e `TeamRoles` (**RESTRICT**). `isResponsible` marca o responsável do lote.
- `LotVehicle` — snapshot da `plate`, motorista opcional e janela planejada
  (`plannedDepartureAt` / `plannedReturnAt`). Referencia `Vehicles` (**RESTRICT**).

---

## 8. Histórico e auditoria

### `lot_status_history`
Toda transição bem-sucedida grava uma entrada (`fromStatus`, `toStatus`, `changedAt`, responsável,
observação). É a trilha de auditoria que responde "o que aconteceu com este lote e quando?".

A gravação do histórico é **best-effort**: falha ao registrar **nunca** derruba uma transição já validada.

### Histórico agregado (`OperationalLotHistoryService`)
Combina alterações de status + movimentos + checkpoints numa lista cronológica única
(`OperationalLotHistoryEntry`), com descrições determinísticas (apenas rótulos, sem texto livre).

**Exibição:** a timeline do lote exibe o histórico agregado, acrescido do registro de criação
(`OperationalLot.createdAt` — dado do próprio lote, não uma linha de histórico).
A ordenação cronológica é aplicada na exibição. Responsável é resolvido pelo snapshot da equipe do lote.

---

## 9. Reserva de estoque — fora de escopo (documentado)

**Não existe reserva, baixa ou bloqueio de disponibilidade de estoque neste módulo.**

- `lot_equipment_items` é uma fotografia; não consome `Equipment.totalQuantity`.
- O cálculo de disponibilidade existente (`EquipmentAvailabilityCalculator`) é **quote-cêntrico**:
  considera `QuoteEquipment` dos orçamentos em status `draft`, `sent` e `approved`.
  Os **Lotes Operacionais não participam** desse cálculo.

### Risco conhecido (R-1)
Dois lotes ativos de orçamentos distintos, com períodos sobrepostos, podem referenciar o mesmo
equipamento sem qualquer detecção — o lote não verifica disponibilidade e não há
`UNIQUE (lot_id, equipment_id)`. A mitigação existente é apenas parcial
(`duplicateActiveLot`, dentro do mesmo orçamento).

Corrigir isso exige decisão de produto (avisar × bloquear) e, para a constraint, uma migration.
**Não implementado.**

---

## 10. Persistência

Oito tabelas (`lib/core/database/tables.dart`), todas com PK `id TEXT` e timestamps em epoch:

| Tabela | FK para o lote | Outras FKs |
|---|---|---|
| `operational_lots` | — | `Quotes` RESTRICT, `TeamMembers` SET NULL |
| `lot_equipment_items` | cascade | `Equipments` RESTRICT |
| `lot_team_members` | cascade | `TeamMembers`, `TeamRoles` RESTRICT |
| `lot_vehicles` | cascade | `Vehicles` RESTRICT, motorista SET NULL |
| `lot_checklist_items` | cascade | — |
| `lot_movements` | cascade | `lot_vehicles` SET NULL, `TeamMembers` SET NULL |
| `lot_checkpoints` | cascade | `TeamMembers` SET NULL |
| `lot_status_history` | cascade | `TeamMembers` SET NULL |

**Implicações das RESTRICT:** enquanto existir lote referenciando um orçamento, equipamento,
colaborador, função ou veículo, esses registros **não podem ser excluídos**.

Migrations existentes: v24→v25 (tabelas de lote) e v26→v27 (`lot_checkpoints`).

> O `delete` de lote existe no repositório (cascade para as 8 filhas, incluindo o histórico) e
> **não está exposto na UI**. Não há ação de exclusão de lote no produto.

---

## 11. Interface (UI Premium homologada)

- Lista "OPERAÇÕES DOS EVENTOS" — cards de resumo por status, filtros, paginação.
- Detalhe "CENTRAL DE OPERAÇÕES" — timeline, pendências, progresso, conferência de equipamentos,
  checklist, equipe, veículos, movimentação e histórico. Uma coluna abaixo de 1000px, duas acima.
- Criação em 2 passos, apenas com orçamentos aprovados.
- Pontos de entrada: shell (Operações), dashboard, orçamento aprovado e PLAY.

Regras de UI que refletem o domínio:
- Lote finalizado/cancelado → barra de ações oculta, controles de quantidade e checklist
  **desabilitados** com aviso explícito de somente leitura.
- "Cancelar lote" exige **confirmação** (operação irreversível).
- Saída com itens não conferidos → **aviso** com confirmação, mas **não** bloqueio
  (o domínio permite; a UI apenas informa).

---

## 12. Integração com o DJ PRO AI (CP-5) — somente leitura

O assistente consulta lotes reais por linguagem natural, mas **não** os cria, não avança
status, não registra movimentação, não faz check-in/out nem fecha checklist. Não existe
intenção, capability, tool nem porta de escrita de lote: a ausência é estrutural, não uma
checagem em tempo de execução que alguém possa esquecer de fazer.

| Peça | Papel |
|------|-------|
| `OperationalLotQueryService` | Leitura pura sobre `OperationalLotRepository` (`listAll` / `findById` / `findByNumber` / `listByQuoteId`). Nunca chama `insert`/`update`/`delete`/`createLot` e nunca toca o DAO. Varredura com teto explícito (`maxScan = 500`). |
| `OperationalLotAssistantReadAdapter` | Traduz a `AssistantReadQuery` genérica para o módulo `operationalLot`. |
| `PlayQueryPlanner` | Roteia linguagem natural de operações (`lote`, `lotes`, `operação`, `LOT-`) para um passo de leitura `PlayModule.operationalLot`. |
| `AssistantIntentType.operationalLotRead` | Intenção determinística de leitura. Não existe a contraparte de escrita. |

Filtros aceitos: `number` (`eq` quando o número público `LOT-AAAA-NNNN` aparece; `contains`
para fragmento), `status` (`eq`/`in` com os nomes canônicos do ciclo operacional) e
`quoteId` (`eq`, uso interno — nunca ecoado na resposta).

Status desconhecido não amplia a busca em silêncio: vira `warning` na metadata da leitura.

### Allowlist de atributos

Chegam ao assistente apenas: `number` (público), `status`, `statusLabel`, `eventName`,
`clientName`, `eventDate`, `eventEndDate` e `venueName`.

Nunca saem: `quoteId`, `responsibleTeamMemberId` e `notes` — a origem comercial e a
conversa interna da operação não são expostas ao modelo.

### Falas de escrita permanecem conversacionais

Frases como "criar um lote", "avançar para preparação", "registrar a saída", "finalizar o
lote" e "excluir o lote" **nunca** viram leitura e não têm para onde mutar: caem no
comportamento conversacional padrão do PLAY, sem tocar o ERP.
