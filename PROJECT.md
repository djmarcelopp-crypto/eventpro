# EventPro ERP

## Visão Geral

O **EventPro ERP** é uma plataforma profissional para gerenciamento de empresas de eventos.

O objetivo é centralizar toda a operação da empresa em um único sistema.

---

## Empresa

DJ Marcelo PP Festas e Eventos

---

## Equipe

| Papel | Responsável |
|-------|-------------|
| Product Owner | Marcelo PP |
| CTO | ChatGPT |
| Software Engineer | Claude |

---

## Stack

| Camada | Tecnologia |
|--------|------------|
| Frontend | Flutter |
| Estado | Riverpod |
| Navegação | GoRouter |
| Persistência local | Drift |
| Banco local | SQLite |

### Integrações futuras (fora do escopo atual)

- Firebase (Auth, Firestore, Storage) — planejado para fase posterior
- Sincronização online/offline — planejado para fase posterior

---

## Status do Projeto

### TASK-024 — Persistência local com Drift

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Infraestrutura Drift (tabelas, `AppDatabase`, schema v1) | ✅ Concluído |
| **CP-B** | Persistência de clientes | ✅ Concluído |
| **CP-C** | Persistência de configurações da empresa | ✅ Concluído |
| **CP-D** | Persistência de catálogo e pacotes | ✅ Concluído |
| **CP-E** | Persistência de orçamentos | ✅ Concluído |
| **CP-F** | Bootstrap e hidratação no startup | ✅ Concluído |
| **CP-G** | Hardening e migrações | ✅ Concluído |
| **CP-H** | Documentação final da task | ✅ Concluído |

**TASK-024 encerrada.** Documento final: `docs/tasks/TASK-024.md`.

### TASK-025 — Agenda

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Migração real de schema v1→v2 e tabela `AgendaBlocks` | ✅ Concluído |
| **CP-B** | Repository, DAO, Mapper e Notifier de bloqueios manuais | ✅ Concluído |
| **CP-C** | Ocupação computada (`AgendaOccupancy`) e detecção de conflitos | ✅ Concluído |
| **CP-D** | Interface e rotas da Agenda | ✅ Concluído |
| **CP-E** | Bootstrap e hidratação no startup | ✅ Concluído |
| **CP-F** | Hardening da integridade do banco | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-025 encerrada.** Documento final: `docs/tasks/TASK-025.md`.

### TASK-026 — Agenda Inteligente e Análise de Disponibilidade

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Motor puro de análise de disponibilidade (`AgendaAvailabilityAnalyzer`) | ✅ Concluído |
| **CP-B** | Serviço de consulta por dia/intervalo/semana/mês | ✅ Concluído |
| **CP-C** | Interpretação determinística de frases em português | ✅ Concluído |
| **CP-D** | Resposta textual determinística | ✅ Concluído |
| **CP-E** | Integração com a interface da Agenda | ✅ Concluído |
| **CP-F** | Hardening do pipeline completo | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-026 encerrada.** Documento final: `docs/tasks/TASK-026.md`.

### TASK-027 — Financeiro

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Fundação do domínio (entidades, enums, validadores, contratos) | ✅ Concluído |
| **CP-B** | Persistência Drift — tabelas, DAOs, mappers, migração v2→v3 | ✅ Concluído |
| **CP-C** | Casos de uso — categorias, lançamentos, status × paidAt | ✅ Concluído |
| **CP-D** | Vínculo `quoteId` + resumo por orçamento (schema v3→v4) | ✅ Concluído |
| **CP-E** | UI, providers, resumo global e filtros | ✅ Concluído |
| **CP-F** | Relatórios por período (reuso de filtros/calculadoras) | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-027 encerrada.** Documento final: `docs/tasks/TASK-027.md`. Regras: `docs/business-rules/financial.md`.

### TASK-028 — Estoque & Equipamentos

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Fundação do domínio (entidades, enums, validadores, contratos) | ✅ Concluído |
| **CP-B** | Persistência Drift — categorias/equipamentos, migração v4→v5 | ✅ Concluído |
| **CP-C** | Casos de uso — EquipmentService / EquipmentCategoryService | ✅ Concluído |
| **CP-D** | QuoteEquipment + serviço + migração v5→v6 | ✅ Concluído |
| **CP-E** | UI, providers, filtros e associação a orçamentos | ✅ Concluído |
| **CP-F** | Disponibilidade dinâmica (calculator + service + providers) | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-028 encerrada.** Documento final: `docs/tasks/TASK-028.md`. Regras: `docs/business-rules/equipment.md`.

### TASK-029 — Equipe & Escalas

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Fundação do domínio (entidades, enums, validadores, contratos) | ✅ Concluído |
| **CP-B** | Persistência Drift — roles/membros, migração v6→v7 | ✅ Concluído |
| **CP-C** | Casos de uso — TeamMemberService / TeamRoleService | ✅ Concluído |
| **CP-D** | QuoteTeamMember + serviço + migração v7→v8 | ✅ Concluído |
| **CP-E** | UI, providers, dashboard e seção em orçamentos | ✅ Concluído |
| **CP-F** | Disponibilidade dinâmica (calculator + service + providers) | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-029 encerrada.** Documento final: `docs/tasks/TASK-029.md`. Regras: `docs/business-rules/team.md`.

### TASK-030 — Logística & Transporte

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Fundação do domínio (entidades, enums, validadores, contratos) | ✅ Concluído |
| **CP-B** | Persistência Drift — tipos/veículos, migração v8→v9 | ✅ Concluído |
| **CP-C** | Casos de uso — VehicleService / VehicleTypeService | ✅ Concluído |
| **CP-D** | QuoteVehicle + serviço + migração v9→v10 | ✅ Concluído |
| **CP-E** | UI, providers, dashboard e seção em orçamentos | ✅ Concluído |
| **CP-F** | Disponibilidade logística dinâmica (calculator + service + providers) | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-030 implementada.** Documento final: `docs/tasks/TASK-030.md`. Regras: `docs/business-rules/logistics.md`.

### TASK-031 — Contratos & Assinaturas (fase MASTER)

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **MVP** | Domínio → persistência v11 → serviços → UI → workflow → docs | ✅ Concluído |
| **Fase MASTER** | Biblioteca de cláusulas (16), modelos Premium (6), cópia automática, editor, pré-visualização e **PDF Premium de 4 páginas** (schema v17→v19) | ✅ Concluído |

**Fase MASTER concluída — PDF Premium aprovado e fechado pelo PO.** Documento final: `docs/tasks/TASK-031-MASTER.md`. Regras: `docs/business-rules/contracts.md`.

### TASK-033 — Dados do Evento: `honoreeName` no orçamento e snapshot congelado no contrato

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Schema: `honoreeName` em `QuoteEventSnapshots`, tabela `ContractEventSnapshots`, migração **v32→v33** com backfill | ✅ Concluído |
| **CP-B** | Camada Dart do snapshot: modelo, mapper, DAO/repositório, providers, hidratação no formulário | ✅ Concluído |
| **CP-C** | Congelamento: `ContractEventSnapshot` criado atomicamente com o contrato | ✅ Concluído |
| **CP-D1** | Domínio da revisão pós-aprovação: `eventDataChanged`, allowlist, before/after | ✅ Concluído |
| **CP-D2** | UI do modo revisão em `/quotes/:id/edit` | ✅ Concluído |
| **CP-E** | PDF do contrato lendo o `ContractEventSnapshot` + `ANIVERSARIANTE` + `{{aniversariante}}` | ✅ Concluído |
| **CP-F** | Testes completos e homologação da suíte | ✅ Concluído |
| **CP-G** | Validação final e Review Pack | ⏳ Pendente |

**TASK-033 implementada até CP-F.** Regras: `docs/business-rules/quotes.md` (Revisão de dados do evento) e `docs/business-rules/contracts.md` (snapshot congelado).

**Estado do banco real (Beta):** migração **v32→v33 já aplicada** em 23/09/2026, precedida do backup `eventpro_beta_v32_pre_v33_event_snapshot_20260923_085421.sqlite`. Backfill confirmado: 3 contratos (`CTR-2026-0001/0002/0003`) com `contract_event_snapshots` criado e `frozen_at` = `generated_at`. `honoree_name` permanece `NULL` nos snapshots antigos — esperado, pois os orçamentos de origem nunca tiveram o campo. Commits aguardam aprovação do PO/CTO.

### TASK-032 — Faturamento & Documentos Fiscais

| Checkpoint | Descrição | Status |
|------------|-----------|--------|
| **CP-A** | Fundação do domínio (entidades, enums, validadores, contratos) | ✅ Concluído |
| **CP-B** | Persistência Drift — invoices/items, migração v11→v12 | ✅ Concluído |
| **CP-C** | Casos de uso — InvoiceService (numeração, totais, transições) | ✅ Concluído |
| **CP-D** | QuoteInvoiceSummary + QuoteInvoiceService | ✅ Concluído |
| **Gate** | Numeração, totais, matriz única, finance desacoplado | ✅ Concluído |
| **CP-E** | UI, providers, dashboard e seção em orçamentos | ✅ Concluído |
| **CP-F** | Fluxo de faturamento (workflow + summary + providers) | ✅ Concluído |
| **CP-G** | Documentação final da task | ✅ Concluído |

**TASK-032 implementada.** Documento final: `docs/tasks/TASK-032.md`. Regras: `docs/business-rules/billing.md`. Commits aguardam aprovação do PO/CTO.

### BUG #01 + BUG #02 — Garantias do Orçamento (homologado no Beta 0.3.8+3)

| Checkpoint | Commit | Status |
|------------|--------|--------|
| BUG #01 — Garantias do orçamento preservadas | `b54896b` (correção) + `e7383c8` (persistência real) | ✅ Homologado |
| BUG #02 — Paginação das Garantias no PDF (4 estilos) | `bffb70a` | ✅ Homologado |

**Checkpoint funcional homologado atual: Beta `0.3.8+3` (HEAD `bfb146b`)**, instalado
e testado manualmente em uso real no Mac pelo Product Owner — **APROVADO**.

- Orçamento de referência: **ORÇAMENTO 008 / ORC-2026-0008**; estilos Básico,
  Premium, Timbrado e Executive verificados, em preview e PDF final.
- BUG #01: o campo `guarantees` (v34) era descartado nas duas reconstruções do
  orçamento (criação do rascunho e ao salvar a edição), e a visualização ignorava
  o fallback de cards padrão. A correção repassa o campo nos dois pontos e extrai
  a lista padrão e a precedência (o texto do orçamento substitui o padrão) para
  `QuoteGuarantees`, fonte única lida pelo PDF e pela visualização, com cobertura
  de persistência real em SQLite/Drift.
- BUG #02: a seção "Garantias" podia ser partida pela quebra de página — nos
  estilos claros o título ficava no rodapé de uma página e os cards iam para a
  seguinte. A seção passou a ser envolta em `pw.Inseparable` (mesmo tratamento de
  Pagamento, Observações e Aceite). Nenhuma regra de garantias mudou.
- Artefato: `~/Desktop/OPPERAI-Beta-0.3.8+3/` (`eventpro.app` + zip + `VERSAO.txt`).
- Suíte **6141 passing / 7 skipped / 0 failures** · `flutter analyze` **0 erro** ·
  `schemaVersion` **36** (inalterado).
- **BUG #03 potencial** (40+ linhas de garantias ainda derrubam a geração do PDF —
  comportamento pré-existente à correção): **registrado, não corrigido**.

### Branch e commit atuais

| Campo | Valor |
|-------|-------|
| Branch | `recovery/eventpro-congelado-aprovado` |
| Último commit | `bfb146b` — `chore(release): incrementar build para 0.3.8+3 no Beta do BUG #02` |
| Alterações locais | Apenas documentação (`PROJECT.md` / `TASKS.md`) — nenhuma alteração de código. CP-5 (Operações/Logística), CP-6 (multi-módulo + faturamento previsto), a trilha CP-P e os BUG #01/#02 foram commitados localmente — **sem push** |
| Próximo checkpoint | **Beta `0.3.8+3` homologado manualmente pelo Product Owner** — checkpoint funcional homologado atual. Fase de desenvolvimento encerrada: **CP-7, CP-8 e BUG #03 não iniciados**, aguardando definição do Product Owner |

---

## Plataformas

- Windows (prioridade MVP)
- Web (segunda prioridade)
- macOS
- Android
- iPhone

---

## Objetivos do Produto

O sistema deverá possuir:

- Cadastro de clientes
- Cadastro de equipamentos, serviços e pacotes (catálogo)
- Orçamentos com geração de PDF
- Configurações da empresa
- Dashboard
- Agenda (propostas, confirmados e bloqueios manuais)
- Financeiro (categorias, lançamentos, resumos e relatórios por período — TASK-027)
- Estoque & Equipamentos (inventário operacional, vínculo a orçamentos e disponibilidade dinâmica — TASK-028)
- Equipe & Escalas (roster, vínculo a orçamentos e disponibilidade dinâmica — TASK-029)
- Logística & Transporte (frota, vínculo a orçamentos e disponibilidade logística dinâmica — TASK-030)
- Contratos & Assinaturas (biblioteca de cláusulas, modelos Premium, cópia automática ao contrato, editor e **PDF Premium de 4 páginas** — TASK-031 + fase MASTER; assinatura digital — fases futuras)
- Faturamento & Documentos Fiscais (faturas/itens por orçamento, totais e fluxo interno — TASK-032; PDF/NF-e/boleto/PIX/bancos — fases futuras)
- Gráficos/exportações financeiras avançadas, reservas efetivas de estoque, check-in/folha de equipe, GPS/rotas e IA — **fases futuras**

---

## MVP em andamento

Funcionalidades entregues ou em desenvolvimento no MVP:

- Dashboard
- Clientes (persistência local — TASK-024 CP-B)
- Catálogo: equipamentos, serviços e pacotes (persistência local — TASK-024 CP-D)
- Orçamentos com PDF e exportação (persistência local do grafo completo — TASK-024 CP-E)
- Configurações da empresa (persistência local — TASK-024 CP-C)
- Agenda: propostas e confirmados computados a partir dos orçamentos + bloqueios manuais persistidos (TASK-025 CP-A a CP-C)
- Agenda Inteligente: consultas de disponibilidade em português, deterministas e sem persistência, integradas à tela de Agenda (TASK-026)
- Financeiro: categorias e lançamentos persistidos (schema v4+), vínculo opcional a orçamentos, resumo global, filtros e relatórios por período (TASK-027)
- Estoque & Equipamentos: categorias e inventário (schema v5), vínculo `quote_equipment` (schema v6), UI de gestão e disponibilidade dinâmica sem persistir quantidades derivadas (TASK-028)
- Equipe & Escalas: funções e colaboradores (schema v7), vínculo `quote_team_members` (schema v8), UI de gestão e disponibilidade dinâmica sem persistir estado derivado (TASK-029)
- Logística & Transporte: tipos e veículos (schema v9), vínculo `quote_vehicles` (schema v10), UI de gestão e disponibilidade logística dinâmica sem persistir estado derivado (TASK-030)
- Contratos & Assinaturas: biblioteca de cláusulas (16, schema v17), cláusulas por contrato como cópias independentes, modelos Premium (6, schema v19), cópia automática de cláusulas ao criar contrato, editor com reordenação/edição, pré-visualização = documento real e **PDF Premium de 4 páginas** com numeração dinâmica e QR de validação (fase MASTER) — assinatura digital permanece futura
- Faturamento & Documentos Fiscais: invoices/items (schema v12), UI de gestão, integração com orçamento/dashboard, resumo financeiro derivado e fluxo interno de status sem PDF/NF-e/banco (TASK-032)
- Hidratação automática de clientes, catálogo, configurações da empresa, orçamentos e bloqueios da Agenda ao iniciar o app (TASK-024 CP-F; TASK-025 CP-E) + **seed idempotente da Biblioteca de Cláusulas e dos Modelos de Contrato** (fase MASTER); Financeiro, Estoque, Equipe, Logística, Contratos (listas) e Faturamento carregam sob demanda ao abrir o módulo

---

## Tema

**Premium Dark**

Cores: Preto · Dourado · Branco

---

## Missão

Criar o melhor software de gestão para empresas de eventos do Brasil.
