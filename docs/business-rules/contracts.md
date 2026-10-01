# Regras de negócio — Contratos & Assinaturas

## Visão geral

O módulo **Contratos & Assinaturas** gerencia:

1. **Biblioteca de Cláusulas** — cláusulas padrão reutilizáveis com aplicabilidade por tipo de evento.
2. **Modelos de Contrato (Premium)** — conjuntos ordenados de cláusulas + categoria + ordem.
3. **Contratos vinculados a orçamentos** — com cópia automática de cláusulas, edição/reordenação, pré-visualização e **geração de PDF Premium**.
4. **Ciclo de vida interno de status** (rascunho → gerado → enviado → assinado), com cancelamento e expiração controlados.

- Persistência local: Drift/SQLite (`schemaVersion` **34**).
- PDF do contrato **implementado e fechado pelo PO**; assinatura digital e integrações externas estão **fora do escopo** desta fase.
- `ContractSignatureStatus` existe no domínio para evolução futura, mas **não** é persistido como coluna do contrato.

Documento de task: `docs/tasks/TASK-031-MASTER.md` (fase MASTER) e `docs/tasks/TASK-031.md` (MVP).

---

## Modelagem

### `ContractStatus`

| Valor | Label | Papel |
|-------|-------|--------|
| `draft` | Rascunho | Criado; ainda não “gerado” |
| `generated` | Gerado | Pronto para envio |
| `sent` | Enviado | Marcado como enviado ao cliente |
| `signed` | Assinado | Estado terminal positivo |
| `cancelled` | Cancelado | Estado terminal negativo |
| `expired` | Expirado | Estado terminal por prazo |

### `ContractClauseApplicability`

| Valor | Label | Uso |
|-------|-------|-----|
| `todos` | Todos | Cláusula aplicável a todos os tipos de evento (default) |
| `casamento` | Casamento | Segmento específico |
| `quinze_anos` | 15 anos | Segmento específico |
| `corporativo` | Corporativo | Segmento específico |
| `show` | Show | Segmento específico |
| `formatura` | Formatura | Segmento específico |
| `outro` | Outro | Segmento específico |

### `ContractTemplateCategory`

| Valor | Label | Uso |
|-------|-------|-----|
| `geral` | Geral | Default |
| `casamento` | Casamento | Categoria do modelo |
| `quinze_anos` | Aniversário / 15 Anos | Categoria do modelo |
| `corporativo` | Evento Corporativo | Categoria do modelo |
| `show` | Show / Produção | Categoria do modelo |
| `formatura` | Formatura | Categoria do modelo |
| `outro` | Outro | Categoria do modelo |

### `ContractClauseLibraryItem`

Cláusula padrão da biblioteca:

| Campo | Regra |
|-------|--------|
| `title` | Obrigatório |
| `summary` | Resumo curto exibido nas listas (opcional) |
| `content` | Texto jurídico integral (obrigatório) |
| `applicability` | `ContractClauseApplicability` (default `todos`) |
| `active` | Default `true`; inativa não é copiada para novos contratos |
| `position` | Ordenação manual na biblioteca |

**Seed:** 16 cláusulas profissionais inseridas somente quando a biblioteca está vazia (idempotente no bootstrap).

### `ContractTemplate`

| Campo | Regra |
|-------|--------|
| `name` | Obrigatório; único case-insensitive entre templates |
| `description` | Opcional |
| `active` | Default `true`; template inativo não pode ser usado em novos contratos |
| `category` | `ContractTemplateCategory` (default `geral`) |
| `sortOrder` | Ordenação manual na listagem |
| `clauses` | `List<ContractTemplateClause>` — referências à biblioteca (ordem + `isMandatory`) |
| Exclusão | Bloqueada se existir qualquer contrato referenciando o template |

**Modelo ≠ Biblioteca:** o modelo define **composição/ordem/obrigatoriedade** referenciando cláusulas da biblioteca; o texto nunca é duplicado no modelo. Ao criar um contrato a partir do modelo, as cláusulas são **copiadas** para o contrato (nunca há vínculo mutável).

**Seed:** 6 modelos Premium (Geral, Casamento, Aniversário/15 Anos, Evento Corporativo, Show/Produção, Formatura) inseridos somente se ausentes (id estável).

### `ContractClause` (cláusula do contrato — cópia)

| Campo | Regra |
|-------|--------|
| `contractId` | FK **CASCADE** para `contracts` |
| `sourceLibraryId` | Origem na biblioteca (nullable; FK **SET NULL**) |
| `position` | Posição no contrato (1, 2, 3…) |
| `title` / `content` | Texto **copiado** — nunca link mutável |
| `editedFromLibrary` | `true` quando o texto foi editado após a cópia |

**Regra fundamental:** o conteúdo é sempre uma **cópia própria** do contrato. Alterações na Biblioteca ou no Modelo **não** alteram contratos já emitidos; editar a cláusula do contrato **não** altera a Biblioteca nem o Modelo.

### `Contract`

| Campo | Regra |
|-------|--------|
| `quoteId` | Orçamento deve existir; FK **RESTRICT** |
| `templateId` | Opcional; se informado, template deve existir e estar **ativo**; FK **SET NULL** |
| `contractNumber` | Obrigatório; único; gerado como `CTR-YYYY-####` quando omitido |
| `status` | Um de `ContractStatus` |
| `generatedAt` / `sentAt` / `signedAt` / `expiresAt` | Timestamps opcionais conforme o fluxo |
| `filePath` | Caminho do PDF gerado/exportado (nullable) |
| `notes` | Texto; default `''` |

### `ContractEventSnapshot` (fotografia do evento — 1:1 com o contrato)

Fotografia congelada dos dados do evento, gravada **uma única vez**, na criação do contrato.

| Campo | Regra |
|-------|--------|
| `contractId` | PK e FK **CASCADE** para `contracts` — a relação é **1:1** |
| `name` / `type` / `eventDate` / `startTime` / `endTime` / `venueName` / `addressSummary` / `guestCount` / `honoreeName` | Dados do evento copiados do orçamento (todos nullable) |
| `eventEndDate` | Data final do evento (nullable). `NULL` = evento de um único dia — o estado de toda fotografia criada antes da v34. Só é preenchida quando o evento termina em dia diferente de `eventDate` |
| `frozenAt` | Instante em que a fotografia foi tirada |

- Criada na migração v33, que também fez o **backfill** dos contratos existentes a partir do orçamento de origem.
- `eventEndDate` foi adicionada na v34, **sem backfill**: a coluna nasce `NULL` em todas as fotografias existentes. Preencher retroativamente o segundo dia inventaria um dado que não existia no instante do congelamento — as fotografias antigas seguem mostrando uma única data, exatamente como foram emitidas.
- No backfill, `frozenAt` usa `contracts.generated_at` com fallback para `created_at` — nunca "agora", para não mentir sobre a data do congelamento.
- O backfill é idempotente (`INSERT OR IGNORE` por `contract_id`) e **nunca** sobrescreve uma fotografia já gravada.
- **Imutável:** não há operação de atualização nem de exclusão. A remoção acompanha o contrato, por `CASCADE`.
- **Escopo restrito aos dados do evento.** Itens, valores, descontos e condições de pagamento continuam vindo do orçamento e não fazem parte desta fotografia.

### DTOs computados (não persistidos)

- `QuoteContractSummary` — agrega contratos de um orçamento (contagem, status mais recente, flags).
- `ContractWorkflowSummary` — próximos status permitidos e flags de ação (`canGenerate`, `canMarkSent`, `canSign`, `canCancel`, `canExpire`).
- `ContractListSummary` — contagens para listagem/dashboard.

---

## Fluxo MASTER (fonte única de verdade)

```text
Orçamento → Criação do Contrato → Cópia das cláusulas aplicáveis
    → Draft → Editar/Revisar → Pré-visualizar PDF → Ajustar
    → Gerar PDF Final → Ver PDF → Marcar como Enviado → Aguardando Assinatura
    → Assinado → Documento Congelado
```

### Cópia automática sem duplicação (regra obrigatória)

1. Ao criar um contrato, copiar as cláusulas recomendadas **somente se o contrato ainda não possuir nenhuma**.
2. **Nunca duplicar** cláusulas já persistidas (mesmo `sourceLibraryId`).
3. Com `templateId`: respeitar EXATAMENTE a composição do modelo (ordem das referências).
4. Sem `templateId`: usar `ContractRecommendedClausesResolver` — mapeia o tipo de evento do orçamento para a categoria e:
   - se existe modelo ativo da categoria, usa a composição dele;
   - senão, usa as cláusulas ATIVAS da biblioteca "Todos" + da categoria, na ordem da biblioteca.
5. Depois da criação, **o contrato passa a ser a única fonte de verdade** — o PDF nunca consulta a biblioteca diretamente.

### Congelamento dos dados do evento (regra obrigatória)

**O `ContractEventSnapshot` é criado e congelado no momento da CRIAÇÃO do contrato.**

```text
ContractService.create()
    → cria o contrato
    → cria o ContractEventSnapshot
    → copia os dados atuais do QuoteEventSnapshot
    → a fotografia torna-se imutável
```

`frozenAt` é o **mesmo instante** do `createdAt` do contrato.

**O momento do congelamento é a criação — não a geração do PDF, nem o envio.**

#### Consequência intencional

Se o contrato já foi criado e o orçamento sofrer, depois, uma correção nos dados do evento, **o contrato NÃO acompanha automaticamente a alteração**. A fotografia permanece exatamente como estava.

Essa correção posterior pertence ao fluxo de **revisão do orçamento** e só se refletiria no contrato por um **novo contrato** ou por uma **ação explícita de sincronização** — mecanismo que **não existe** e **não deve ser criado** por inferência. Enquanto essa regra não for formalmente definida, o contrato e o orçamento divergem de forma deliberada, e o contrato continua sendo a fonte de verdade do que foi pactuado.

A mesma lógica vale para as transições de status (`generated` → `sent` → `signed`): nenhuma delas recria, regrava ou atualiza a fotografia.

#### Atomicidade

Contrato, fotografia do evento e cópia das cláusulas são gravados na **mesma transação**. Uma falha em qualquer etapa desfaz tudo — nunca sobra contrato sem fotografia, nem fotografia sem contrato.

### PDF sem cláusulas (estado honesto)

É **proibido** qualquer fallback para cláusulas padrão/demonstração. Se `ContractClauses` estiver vazio:

- **não** inventar cláusulas;
- **não** consultar a biblioteca na geração;
- mostrar estado honesto no detalhe/PDF e orientar o usuário a adicionar as cláusulas recomendadas.

### Fluxo contratual (workflow)

### Happy path

```text
draft → generated → sent → signed
```

### Cancelamento

Permitido a partir de: `draft`, `generated`, `sent`.
Bloqueado a partir de: `signed`, `cancelled`, `expired`.

### Expiração

Permitida a partir de: `generated`, `sent`.
**Nunca** a partir de: `signed` (nem `draft` / terminais).

### Bloqueios obrigatórios

| Situação | Resultado |
|----------|-----------|
| Assinar após cancelamento | Bloqueado (`cannotSignCancelled`) |
| Cancelar após assinatura | Bloqueado (`cannotCancelSigned`) |
| Regressão no happy path (ex.: `sent` → `generated`) | Bloqueado (`invalidTransition`) |
| Expirar contrato assinado | Bloqueado (`invalidTransition`) |
| Editar cláusulas de contrato ENVIADO | Bloqueado (conteúdo já enviado) |
| Editar cláusulas de contrato ASSINADO | Bloqueado (documento congelado) |

**Fonte única da matriz:** `ContractWorkflowService` (`forwardTransitions`, `cancellableStatuses`, `expirableStatuses`, `canTransition`, `wouldRegress`).

**Política de edição de cláusulas:** `ContractClauseEditPolicy` — RASCUNHO/GERADO editável; ENVIADO não editável; ASSINADO congelado.

---

## PDF do contrato

### Fonte de dados (somente dados reais)

`ContractPdfGeneratorService` gera o PDF exclusivamente a partir de:

- `Contract` persistido (+ `notes`, número, status);
- `Quote` vinculado (snapshots de cliente/evento/empresa, itens, valor, condições de pagamento);
- `CompanyProfile` das configurações quando o orçamento não possui snapshot de empresa;
- **`ContractClauses` persistidas** (ordenadas por `position`) — fonte única de cláusulas jurídicas.

### Numeração dinâmica

- Nenhuma cláusula fixa no builder.
- `_clauseOrdinal`: posição 1 → `CLÁUSULA PRIMEIRA`, posição 2 → `CLÁUSULA SEGUNDA`, …, posição 16 → `CLÁUSULA DÉCIMA SEXTA`, até ordinais compostos (NONAGÉSIMA NONA).
- Título/número acompanha a posição real após reordenação.
- Texto introdutório **não numerado** (`INTRODUÇÃO`).

### Estrutura do documento (4 páginas, referência MASTER)

1. Identidade do contrato + partes + evento + valor (dados reais).
2. Cláusulas numeradas sequencialmente.
3. Tabela de serviços (itens do orçamento) + disposições finais.
4. **Disposições finais → Observações → Assinaturas (CONTRATANTE/CONTRATADA) → VALIDAÇÃO DO DOCUMENTO → QR Code** com número de verificação.

Identidade visual: papel off-white, grafite, dourado discreto, tipografia editorial (Playfair nos títulos), linhas finas e bastante respiro. Paginação editorial: keep-together de cláusulas pequenas/médias, widow control no título, tabela de serviços sem cortar linhas.

### Pré-visualização = mesmo documento real

`ContractPdfPreviewScreen` gera o **mesmo documento** da geração final (mesmo `ContractPdfGeneratorService`). Nenhum conteúdo paralelo ou mock. Alterações devem estar salvas antes de abrir a pré-visualização.

### Exportação e `filePath`

- "GERAR PDF FINAL" exporta, persiste o caminho real em `Contract.filePath` e abre o arquivo no visualizador padrão.
- "VER PDF" abre `filePath` existente; se ausente, orienta a gerar.
- Regenerar após edição **substitui/atualiza** o PDF anterior.
- O PDF **não é editável manualmente**: o Contrato é o documento editável; o PDF é a representação gerada.

---

## Regras de serviço (resumo)

- Número de contrato único (case-insensitive) após normalização.
- Template inativo / inexistente bloqueia criação com `templateId`.
- Exclusão de template bloqueada se em uso.
- Orçamento inexistente bloqueia criação.
- Cópia de cláusulas respeita a composição do modelo; nunca duplica cláusulas persistidas.
- Cláusulas inativas da biblioteca não podem ser adicionadas a contratos.
- UI **não** contém regras de transição nem de edição — apenas apresenta Result Objects.

---

## Integrações

| Superfície | Comportamento |
|------------|----------------|
| Detalhe do orçamento | Seção “Contrato” → `QuoteContractsScreen` (gerar, status, cancelar, datas) |
| Dashboard | Atalho do módulo + cards (rascunho / enviados / assinados / expirados) |
| Router | `/contracts`, `/contracts/templates`, `/contracts/clauses`, `/contracts/templates/new`, `/contracts/templates/:id`, `/contracts/:id`, `/contracts/:id/edit`, `/contracts/:id/pdf`, `/quotes/:id/contracts` |
| Bootstrap | Seed idempotente da Biblioteca (16 cláusulas) e dos Modelos (6) no `appBootstrapProvider` |
| DJ PRO AI (PLAY) | Consulta **somente leitura** por número público `CTR-AAAA-NNNN`, listagem por status e abertura do detalhe via link de evidência. Nunca cria, edita, aprova, cancela ou altera contrato. |

---

## Integração com o DJ PRO AI (CP-4) — somente leitura

O assistente consulta contratos reais e abre o resumo/detalhes, mas **não** os
cria, edita, aprova, cancela ou altera. Não existe intenção, capability, tool
nem porta de escrita de contrato: a ausência é estrutural, não uma checagem em
tempo de execução que alguém possa esquecer de fazer.

| Peça | Papel |
|------|-------|
| `ContractQueryService` | Leitura pura sobre `ContractRepository` (`listAll` / `findById` / `listByQuoteId`). Nunca chama `insert`/`update`/`delete` e nunca toca o DAO. Varredura com teto explícito (`maxScan = 500`). |
| `ContractAssistantReadAdapter` | Traduz a `AssistantReadQuery` genérica para o módulo `contract`. |
| `ContractsPlayContractSummaryAdapter` | Implementa `PlayContractSummaryPort` — resumo por número público. |
| `PlayQueryPlanner` | Roteia linguagem natural de contrato (`contrato`, `contratos`, `vigência`, `ctr-`) para um passo de leitura `PlayModule.contract`. |
| `AssistantIntentType.contractRead` | Intenção determinística de leitura. Não existe a contraparte de escrita. |

### Allowlist de atributos

Chegam ao assistente apenas: número público (`contractNumber`), `status`, as
datas (`createdAt`, `updatedAt`, `generatedAt`, `sentAt`, `signedAt`,
`expiresAt`) e o **número público** do orçamento de origem (`quoteNumber`).

Nunca saem: `contract.id`, `quoteId`, `filePath`, `templateId`, `notes` — nem o
objeto `Contract`, nem `ContractEventSnapshot`.

### Número público

`CTR-AAAA-NNNN`, exatamente a gramática emitida por
`ContractService._nextContractNumber`. Sem número canônico, a consulta é
recusada **antes** de tocar o ERP — e um `ORC-` nunca é aceito como contrato.

### Invariantes preservados

- `ContractEventSnapshot` e `QuoteEventSnapshot` intactos — o CP-4 não passa por eles.
- Imutabilidade do snapshot após a criação do contrato intacta.
- Escrita de contrato continua exclusiva da UI do módulo, com os bloqueios atuais.

---

## Limitações atuais

- Sem assinatura digital / provedores externos.
- Sem envio automático (e-mail/WhatsApp).
- Sem auditoria de eventos de assinatura.
- `ContractSignatureStatus` ainda não persistido no contrato.
- Contratos são carregados sob demanda (listas); apenas o seed de Biblioteca/Modelos roda no bootstrap.

---

## Evolução futura

- Assinatura digital e persistência de `ContractSignatureStatus`.
- Auditoria de eventos de assinatura.
- Notificações de envio/expiração.
- Hidratação completa opcional dos contratos no bootstrap, se necessário.

Arquitetura: `ARCHITECTURE.md` (feature `contracts/`, schema v19). Tasks: `docs/tasks/TASK-031-MASTER.md` e `docs/tasks/TASK-031.md`.
