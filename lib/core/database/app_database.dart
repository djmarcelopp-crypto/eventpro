import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'database_path.dart';
import 'tables.dart';

part 'app_database.g.dart';
part 'daos/clients_dao.dart';
part 'daos/company_profiles_dao.dart';
part 'daos/catalog_dao.dart';
part 'daos/quotes_dao.dart';
part 'daos/agenda_blocks_dao.dart';
part 'daos/financial_categories_dao.dart';
part 'daos/financial_entries_dao.dart';
part 'daos/equipment_categories_dao.dart';
part 'daos/equipments_dao.dart';
part 'daos/quote_equipment_dao.dart';
part 'daos/team_roles_dao.dart';
part 'daos/team_members_dao.dart';
part 'daos/quote_team_members_dao.dart';
part 'daos/vehicle_types_dao.dart';
part 'daos/vehicles_dao.dart';
part 'daos/quote_vehicles_dao.dart';
part 'daos/contract_templates_dao.dart';
part 'daos/contract_template_clauses_dao.dart';
part 'daos/contracts_dao.dart';
part 'daos/contract_clause_library_dao.dart';
part 'daos/contract_clauses_dao.dart';
part 'daos/invoices_dao.dart';
part 'daos/invoice_items_dao.dart';
part 'daos/user_feedbacks_dao.dart';
part 'daos/agenda_quick_notes_dao.dart';
part 'daos/operational_lots_dao.dart';
part 'daos/lot_equipment_items_dao.dart';
part 'daos/lot_team_members_dao.dart';
part 'daos/lot_vehicles_dao.dart';
part 'daos/lot_checklist_items_dao.dart';
part 'daos/lot_movements_dao.dart';
part 'daos/lot_checkpoints_dao.dart';
part 'daos/lot_status_history_dao.dart';
part 'daos/whatsapp_interactions_dao.dart';
part 'daos/invoice_number_sequences_dao.dart';

@DriftDatabase(
  tables: [
    Clients,
    CatalogItems,
    CatalogPackageComponents,
    CompanyProfiles,
    Quotes,
    QuoteClientSnapshots,
    QuoteEventSnapshots,
    QuoteCompanySnapshots,
    QuoteLineItems,
    QuoteLinePackageComponents,
    QuoteStatusHistory,
    QuoteNumberSequences,
    QuoteRevisionChanges,
    AgendaBlocks,
    FinancialCategories,
    FinancialEntries,
    EquipmentCategories,
    Equipments,
    QuoteEquipmentItems,
    TeamRoles,
    TeamMembers,
    QuoteTeamMembers,
    VehicleTypes,
    Vehicles,
    QuoteVehicles,
    ContractTemplates,
    ContractTemplateClauses,
    Contracts,
    ContractClauseLibrary,
    ContractClauses,
    Invoices,
    InvoiceItems,
    UserFeedbacks,
    AgendaQuickNotes,
    OperationalLots,
    LotEquipmentItems,
    LotTeamMembers,
    LotVehicles,
    LotChecklistItems,
    LotMovements,
    LotCheckpoints,
    LotStatusHistory,
    WhatsAppInteractions,
    InvoiceNumberSequences,
  ],
  daos: [
    ClientsDao,
    CompanyProfilesDao,
    CatalogDao,
    QuotesDao,
    AgendaBlocksDao,
    FinancialCategoriesDao,
    FinancialEntriesDao,
    EquipmentCategoriesDao,
    EquipmentsDao,
    QuoteEquipmentDao,
    TeamRolesDao,
    TeamMembersDao,
    QuoteTeamMembersDao,
    VehicleTypesDao,
    VehiclesDao,
    QuoteVehiclesDao,
    ContractTemplatesDao,
    ContractTemplateClausesDao,
    ContractsDao,
    ContractClauseLibraryDao,
    ContractClausesDao,
    InvoicesDao,
    InvoiceItemsDao,
    UserFeedbacksDao,
    AgendaQuickNotesDao,
    OperationalLotsDao,
    LotEquipmentItemsDao,
    LotTeamMembersDao,
    LotVehiclesDao,
    LotChecklistItemsDao,
    LotMovementsDao,
    LotCheckpointsDao,
    LotStatusHistoryDao,
    WhatsAppInteractionsDao,
    InvoiceNumberSequencesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.open({QueryExecutor? executor}) {
    return AppDatabase(executor ?? _openConnection());
  }

  factory AppDatabase.forTesting(File file) {
    return AppDatabase(NativeDatabase.createInBackground(file));
  }

  @override
  int get schemaVersion => 31;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
      // Salvaguarda idempotente genérica: adiciona a coluna SOMENTE se ela
      // ainda não existir. A inspeção em `PRAGMA table_info` cobre bancos
      // legados com `user_version` atrasado (ex.: banco do container v15 com
      // colunas de v16–v24 já aplicadas), onde um `addColumn` cego falharia
      // com "duplicate column name" e quebraria o bootstrap.
      Future<void> ensureColumn(TableInfo table, GeneratedColumn column) async {
        final columns = await customSelect(
          'PRAGMA table_info(${table.actualTableName})',
        ).get();
        final names = {for (final row in columns) row.read<String>('name')};
        if (!names.contains(column.name)) {
          await migrator.addColumn(table, column);
        }
      }

      // Salvaguarda idempotente para as colunas `category`/`sort_order` da
      // tabela `contract_templates` (introduzidas na v19).
      //
      // Cobre três caminhos:
      // 1. upgrade normal v18 → v19 (as colunas são adicionadas);
      // 2. saltos de versões (ex.: v15 → v24, onde o bloco estrito
      //    `from == 18` era pulado e a tabela pré-existente da v11 ficava sem
      //    as colunas — foi o que ocorreu com o banco local real do PO);
      // 3. remediação do banco legado real na migração v25 → v26.
      //
      // A inspeção em `PRAGMA table_info` garante que nunca há duplicação de
      // coluna em nenhum caminho, e `ALTER TABLE ADD COLUMN` é não destrutiva.
      Future<void> ensureContractTemplateColumns() async {
        final hasTemplateTable = await customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name = 'contract_templates'",
        ).get();
        if (hasTemplateTable.isEmpty) return;
        await ensureColumn(contractTemplates, contractTemplates.category);
        await ensureColumn(contractTemplates, contractTemplates.sortOrder);
      }

      // TASK-025 CP-A — primeira migração real do projeto: v1 (schema
      // congelado da TASK-024) não tinha `agenda_blocks`. Nenhuma tabela
      // existente é alterada; apenas a tabela nova é criada.
      if (from == 1 && to >= 2) {
        await migrator.createTable(agendaBlocks);
      }
      // TASK-027 CP-B — v2 (schema após a TASK-025) não tinha as tabelas do
      // domínio Financeiro. Nenhuma tabela existente é alterada; apenas as
      // tabelas novas são criadas. Cobre tanto quem já estava na v2 quanto
      // quem ainda está na v1 e salta direto para a v3.
      if (from <= 2 && to >= 3) {
        await migrator.createTable(financialCategories);
        await migrator.createTable(financialEntries);
      }
      // TASK-027 CP-D — links FinancialEntries to the existing Quote/event
      // aggregate (single source of truth, no data duplication). v3 already
      // had `financial_entries` but without `quoteId`; existing rows simply
      // get `quoteId = NULL` (no event) after the column is added.
      //
      // Strict `from == 3` (not `<= 3`): when jumping from v1/v2 straight to
      // v4, `createTable(financialEntries)` above already builds the table
      // from the *current* definition — which already includes `quoteId` —
      // so adding the column again here would fail with "duplicate column".
      if (from == 3 && to >= 4) {
        await ensureColumn(financialEntries, financialEntries.quoteId);
      }
      // TASK-028 CP-B — v4 (schema após a TASK-027) não tinha as tabelas do
      // domínio Estoque & Equipamentos. Nenhuma tabela existente é alterada;
      // apenas as tabelas novas são criadas. Cobre quem já estava na v4 e
      // quem salta de versões anteriores direto para a v5.
      if (from <= 4 && to >= 5) {
        await migrator.createTable(equipmentCategories);
        await migrator.createTable(equipments);
      }
      // TASK-028 CP-D — vínculos quote ↔ equipment. Nenhuma tabela existente
      // é alterada; apenas `quote_equipment` é criada.
      if (from <= 5 && to >= 6) {
        await migrator.createTable(quoteEquipmentItems);
      }
      // TASK-029 CP-B — domínio Equipe & Escalas. Nenhuma tabela existente
      // é alterada; apenas `team_roles` e `team_members` são criadas.
      if (from <= 6 && to >= 7) {
        await migrator.createTable(teamRoles);
        await migrator.createTable(teamMembers);
      }
      // TASK-029 CP-D — vínculos quote ↔ equipe. Nenhuma tabela existente
      // é alterada; apenas `quote_team_members` é criada.
      if (from <= 7 && to >= 8) {
        await migrator.createTable(quoteTeamMembers);
      }
      // TASK-030 CP-B — domínio Logística & Transporte. Nenhuma tabela
      // existente é alterada; apenas `vehicle_types` e `vehicles` são criadas.
      if (from <= 8 && to >= 9) {
        await migrator.createTable(vehicleTypes);
        await migrator.createTable(vehicles);
      }
      // TASK-030 CP-D — vínculos quote ↔ veículo. Nenhuma tabela existente
      // é alterada; apenas `quote_vehicles` é criada.
      if (from <= 9 && to >= 10) {
        await migrator.createTable(quoteVehicles);
      }
      // TASK-031 CP-B — domínio Contratos & Assinaturas. Nenhuma tabela
      // existente é alterada; apenas `contract_templates` e `contracts`.
      if (from <= 10 && to >= 11) {
        await migrator.createTable(contractTemplates);
        await migrator.createTable(contracts);
      }
      // TASK-032 CP-B — domínio Faturamento. Nenhuma tabela existente é
      // alterada; apenas `invoices` e `invoice_items`.
      if (from <= 11 && to >= 12) {
        await migrator.createTable(invoices);
        await migrator.createTable(invoiceItems);
      }
      // LOTE 6 — coleta de feedback do usuário. Nenhuma tabela existente é
      // alterada; apenas `user_feedbacks` é criada.
      if (from <= 12 && to >= 13) {
        await migrator.createTable(userFeedbacks);
      }
      // PLAY 024 — Notas rápidas da Agenda. Apenas `agenda_quick_notes` é
      // criada; nenhuma tabela existente é alterada.
      if (from <= 13 && to >= 14) {
        await migrator.createTable(agendaQuickNotes);
      }
      // PLAY 024 — as notas passam a pertencer a um DIA (dayKey) e
      // opcionalmente a um compromisso (occupancyId). Quem criou a tabela na
      // v14 (only occupancyId) ganha a coluna `dayKey`.
      if (from == 14 && to >= 15) {
        await ensureColumn(agendaQuickNotes, agendaQuickNotes.dayKey);
      }
      // FASE 3 ORÇAMENTOS — Etapa 1 (fundação de dados): suporte a revisão,
      // responsável e condições comerciais no orçamento, além do registro
      // persistente de alterações pós-aprovação. Nenhuma coluna existente é
      // alterada; apenas colunas novas (nullable ou com default) e a tabela
      // `quote_revision_changes`. O motor financeiro e os snapshots são
      // preservados intactos.
      //
      // Usa `from <= 15` (não `== 15`) porque quem pula de versões anteriores
      // direto para a v16 precisa das mesmas colunas/tabela.
      if (from <= 15 && to >= 16) {
        await ensureColumn(quotes, quotes.revision);
        await ensureColumn(quotes, quotes.responsibleName);
        await ensureColumn(quotes, quotes.paymentTerms);
        await migrator.createTable(quoteRevisionChanges);
      }
      // CONTRATOS FASE 2 — cláusulas do contrato + biblioteca de cláusulas.
      // Nenhuma tabela existente é alterada; apenas as tabelas novas são
      // criadas. `from <= 16` cobre quem salta de versões anteriores direto
      // para a v17.
      if (from <= 16 && to >= 17) {
        await migrator.createTable(contractClauseLibrary);
        await migrator.createTable(contractClauses);
      }
      // CONTRATOS FASE 3 — biblioteca de cláusulas enriquecida: aplicabilidade
      // (categoria do evento) e resumo curto. Nenhuma tabela/coluna existente é
      // alterada; apenas colunas novas (aplicabilidade com default 'todos' e
      // resumo nullable).
      //
      // Estrito `from == 17` (não `<= 17`): quem salta direto de versões
      // anteriores para a v18 passa primeiro pelo bloco v17, onde
      // `createTable(contractClauseLibrary)` já cria a tabela com a definição
      // atual (que inclui as duas colunas novas). Adicionar as colunas de novo
      // falharia com "duplicate column".
      if (from == 17 && to >= 18) {
        await ensureColumn(
          contractClauseLibrary,
          contractClauseLibrary.applicability,
        );
        await ensureColumn(
          contractClauseLibrary,
          contractClauseLibrary.summary,
        );
      }
      // MODELOS DE CONTRATO PREMIUM — os modelos passam a ter categoria e
      // ordem, e as cláusulas dos modelos são persistidas em
      // `contract_template_clauses`. Nenhuma coluna existente é alterada;
      // apenas colunas novas (com default) e a tabela nova são criadas.
      //
      // `category`/`sort_order` usam a salvaguarda idempotente acima (cobre o
      // upgrade normal v18 → v19, saltos de versões e a remediação v25 → v26).
      if (to >= 19) {
        await ensureContractTemplateColumns();
      }
      if (from <= 18 && to >= 19) {
        await migrator.createTable(contractTemplateClauses);
      }
      // PLAY ESTOQUE & EQUIPAMENTOS — foto do equipamento. Adiciona a coluna
      // nullable `imageReference` à tabela `equipment` (criada na v5).
      //
      // `from >= 5`: bancos que já possuem a tabela ganham a coluna via
      // `addColumn`. Bancos em versões anteriores à v5 recriam a tabela no
      // bloco v5 acima com a definição atual (que já inclui a coluna), então
      // `addColumn` aí falharia com duplicate column — por isso o limite
      // inferior. A checagem no `sqlite_master` é a salvaguarda para bancos
      // legados parciais (fotografias de domínio nos testes) sem a tabela.
      if (from >= 5 && from < 20 && to >= 20) {
        final hasEquipmentTable = await customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name = 'equipment'",
        ).get();
        if (hasEquipmentTable.isNotEmpty) {
          await ensureColumn(equipments, equipments.imageReference);
        }
      }
      // PLAY ESTOQUE & EQUIPAMENTOS — código de barras do equipamento. Adiciona
      // a coluna nullable `barcode` à tabela `equipment` (criada na v5).
      //
      // Mesmas salvaguardas do bloco `imageReference`: `from >= 5` porque
      // bancos anteriores à v5 recriam a tabela no bloco v5 com a definição
      // atual (que já inclui a coluna) — `addColumn` aí falharia com duplicate
      // column. A checagem no `sqlite_master` protege bancos legados parciais
      // (fotografias de domínio nos testes) sem a tabela.
      if (from >= 5 && from < 21 && to >= 21) {
        final hasEquipmentTable = await customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name = 'equipment'",
        ).get();
        if (hasEquipmentTable.isNotEmpty) {
          await ensureColumn(equipments, equipments.barcode);
        }
      }
      // PLAY EQUIPE & ESCALAS — ficha profissional completa do colaborador:
      // foto, dados de pagamento (cadastrais) e avaliação profissional.
      // Adiciona colunas nullable à tabela `team_members` (criada na v7).
      //
      // `from >= 7`: bancos que já possuem a tabela ganham as colunas via
      // `addColumn`. Bancos em versões anteriores à v7 recriam a tabela no
      // bloco v7 acima com a definição atual (que já inclui as colunas), então
      // `addColumn` aí falharia com duplicate column — por isso o limite
      // inferior. A checagem no `sqlite_master` é a salvaguarda para bancos
      // legados parciais (fotografias de domínio nos testes) sem a tabela.
      if (from >= 7 && from < 22 && to >= 22) {
        final hasTeamMembersTable = await customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name = 'team_members'",
        ).get();
        if (hasTeamMembersTable.isNotEmpty) {
          await ensureColumn(teamMembers, teamMembers.photoReference);
          await ensureColumn(teamMembers, teamMembers.pix);
          await ensureColumn(teamMembers, teamMembers.bank);
          await ensureColumn(teamMembers, teamMembers.agency);
          await ensureColumn(teamMembers, teamMembers.account);
          await ensureColumn(teamMembers, teamMembers.accountType);
          await ensureColumn(teamMembers, teamMembers.professionalRating);
        }
      }
      // PLAY EQUIPE & ESCALAS — ajuste final: identificação do titular da
      // chave PIX. Adiciona a coluna nullable `pix_holder_name` à tabela
      // `team_members` (criada na v7).
      //
      // `from >= 7`: bancos que já possuem a tabela ganham a coluna via
      // `addColumn`. Bancos em versões anteriores à v7 recriam a tabela no
      // bloco v7 acima com a definição atual (que já inclui a coluna), então
      // `addColumn` aí falharia com duplicate column — por isso o limite
      // inferior. A checagem no `sqlite_master` é a salvaguarda para bancos
      // legados parciais (fotografias de domínio nos testes) sem a tabela.
      if (from >= 7 && from < 23 && to >= 23) {
        final hasTeamMembersTable = await customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name = 'team_members'",
        ).get();
        if (hasTeamMembersTable.isNotEmpty) {
          await ensureColumn(teamMembers, teamMembers.pixHolderName);
        }
      }
      // PLAY EQUIPE & ESCALAS — ajuste final de pagamento: tipo do titular da
      // conta (`account_holder_type`). Adiciona a coluna nullable à tabela
      // `team_members` (criada na v7).
      //
      // Mesmo padrão do bloco acima: `from >= 7` para bancos que já possuem a
      // tabela; bancos anteriores à v7 recriam a tabela no bloco v7 com a
      // definição atual (que já inclui a coluna). A checagem no `sqlite_master`
      // é a salvaguarda para bancos legados parciais nos testes.
      if (from >= 7 && from < 24 && to >= 24) {
        final hasTeamMembersTable = await customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name = 'team_members'",
        ).get();
        if (hasTeamMembersTable.isNotEmpty) {
          await ensureColumn(teamMembers, teamMembers.accountHolderType);
        }
      }
      // LOTE OPERACIONAL (FASE 3B) — v24 (schema após a FASE 3A) não tinha o
      // domínio operacional. Nenhuma tabela existente é alterada; apenas as 6
      // tabelas novas são criadas: `operational_lots`, `lot_equipment_items`,
      // `lot_team_members`, `lot_vehicles`, `lot_checklist_items` e
      // `lot_movements`. `from <= 24` cobre quem salta de versões anteriores
      // direto para a v25 (as tabelas são criadas a partir da definição atual).
      if (from <= 24 && to >= 25) {
        await migrator.createTable(operationalLots);
        await migrator.createTable(lotEquipmentItems);
        await migrator.createTable(lotTeamMembers);
        await migrator.createTable(lotVehicles);
        await migrator.createTable(lotChecklistItems);
        await migrator.createTable(lotMovements);
        // `createTable` cria apenas a tabela — os índices anotados
        // (`@TableIndex`) são criados explicitamente aqui (o `createAll`
        // só roda no onCreate de bancos novos).
        await migrator.createIndex(idxOperationalLotsQuoteId);
        await migrator.createIndex(idxOperationalLotsNumber);
        await migrator.createIndex(idxOperationalLotsStatus);
        await migrator.createIndex(idxOperationalLotsCreatedAt);
        await migrator.createIndex(idxLotEquipmentItemsLotId);
        await migrator.createIndex(idxLotEquipmentItemsEquipmentId);
        await migrator.createIndex(idxLotTeamMembersLotId);
        await migrator.createIndex(idxLotTeamMembersTeamMemberId);
        await migrator.createIndex(idxLotTeamMembersRoleId);
        await migrator.createIndex(idxLotVehiclesLotId);
        await migrator.createIndex(idxLotVehiclesVehicleId);
        await migrator.createIndex(idxLotVehiclesDriverId);
        await migrator.createIndex(idxLotChecklistItemsLotOrder);
        await migrator.createIndex(idxLotMovementsLotOccurred);
        await migrator.createIndex(idxLotMovementsVehicleId);
      }
      // REMEDIAÇÃO DO BANCO LEGADO REAL (v25 → v26) — o banco local do PO
      // chegou à v25 sem `category`/`sort_order` em `contract_templates`
      // (salto v15 → v24 pulou o bloco v19). A salvaguarda idempotente acima
      // adiciona as colunas ausentes de forma não destrutiva; nenhum dado é
      // alterado ou removido. Bancos já na v26 com as colunas presentes não
      // são afetados (a inspeção em `PRAGMA table_info` torna a operação um
      // no-op).
      if (from <= 25 && to >= 26) {
        await ensureContractTemplateColumns();
      }
      // LOGÍSTICA + CHECKPOINT (FASE 3F) — v26 não tinha o histórico de status
      // nem os checkpoints operacionais do ciclo logístico. Nenhuma tabela
      // existente é alterada; apenas as 2 tabelas novas são criadas:
      // `lot_checkpoints` e `lot_status_history`. `from <= 26` cobre saltos de
      // versões anteriores direto para a v27.
      if (from <= 26 && to >= 27) {
        await migrator.createTable(lotCheckpoints);
        await migrator.createTable(lotStatusHistory);
        // `createTable` cria apenas a tabela — os índices anotados
        // (`@TableIndex`) são criados explicitamente aqui.
        await migrator.createIndex(idxLotCheckpointsLotOccurred);
        await migrator.createIndex(idxLotCheckpointsLotType);
        await migrator.createIndex(idxLotStatusHistoryLotChanged);
      }
      // WHATSAPP MVP (FASE LOTE BETA — D1) — v27 não tinha o registro local de
      // interações WhatsApp. Nenhuma tabela existente é alterada; apenas a
      // tabela `whatsapp_interactions` é criada. `from <= 27` cobre saltos de
      // versões anteriores direto para a v28.
      if (from <= 27 && to >= 28) {
        await migrator.createTable(whatsAppInteractions);
        // `createTable` cria apenas a tabela — os índices anotados
        // (`@TableIndex`) são criados explicitamente aqui.
        await migrator.createIndex(idxWhatsappInteractionsWamid);
        await migrator.createIndex(idxWhatsappInteractionsCreatedAt);
      }
      // AGENDA — ESCOPO DO COMPROMISSO (v29): a tabela `agenda_blocks` ganha a
      // coluna `scope` (commercial/personal) para que o usuário defina na
      // criação se o compromisso é OPERAÇÃO ou LIFE. Idempotente via
      // `ensureColumn` (não-destrutivo); linhas existentes herdam o default
      // `commercial` (comportamento legado). A tabela só é tocada quando já
      // existe no banco — em bancos legados que saltam direto para uma versão
      // alta, a `agenda_blocks` pode ainda não ter sido criada neste caminho.
      if (from <= 28 && to >= 29) {
        final hasAgendaTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'agenda_blocks'",
        ).get();
        if (hasAgendaTable.isNotEmpty) {
          await ensureColumn(agendaBlocks, agendaBlocks.scope);
        }
      }
      // FATURAMENTO — SEQUÊNCIA DE NÚMEROS (v30): passa a gravar o maior
      // número `INV-YYYY-####` já utilizado por ano numa tabela monotônica,
      // para que um número nunca seja reutilizado após a exclusão da fatura.
      // Nenhuma tabela existente é alterada; apenas a nova
      // `invoice_number_sequences` é criada e populada a partir das faturas
      // existentes, garantindo continuidade depois da migração.
      //
      // `from <= 29`: bancos que saltam de versões anteriores direto para a
      // v30 também precisam da tabela (criada vazia) e do backfill.
      if (from <= 29 && to >= 30) {
        await migrator.createTable(invoiceNumberSequences);

        // Backfill idempotente: para cada ano, fixa o watermark no maior
        // sufixo `####` encontrado entre as faturas AUTO numeradas vivas
        // (`INV-YYYY-####`). Se a tabela `invoices` ainda não existir (DB
        // muito antigo/prune de testes), pula a leitura com segurança. Se a
        // linha já tiver sido gravada (re-migração parcial),
        // `insertOnConflictUpdate` não regride o valor.
        final hasInvoicesTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'invoices'",
        ).get();
        if (hasInvoicesTable.isNotEmpty) {
          final invoiceNumbers = await customSelect(
            "SELECT invoice_number FROM invoices",
          ).get();
          final watermark = <int, int>{};
          for (final row in invoiceNumbers) {
            final number = row
                .read<String>('invoice_number')
                .trim()
                .toUpperCase();
            final match = RegExp(r'^INV-(\d{4})-(\d+)$').firstMatch(number);
            if (match == null) continue;
            final year = int.parse(match.group(1)!);
            final sequence = int.parse(match.group(2)!);
            final current = watermark[year] ?? 0;
            if (sequence > current) watermark[year] = sequence;
          }
          for (final entry in watermark.entries) {
            await into(invoiceNumberSequences).insertOnConflictUpdate(
              InvoiceNumberSequencesCompanion.insert(
                year: Value(entry.key),
                lastSequence: entry.value,
              ),
            );
          }
        }
      }
      // FATURAMENTO → FINANCEIRO — RECEITA AUTOMÁTICA (v31): integração que
      // cria a receita no Financeiro quando a fatura é paga. Adiciona a
      // coluna `financial_entries.invoice_id` (nullable — lançamentos manuais
      // seguem sem fatura) e o índice único `idx_financial_entries_invoice_id`
      // que garante "1 fatura paga = 1 receita automática" no nível do banco.
      // Histórico existente não é alterado: linhas atuais ficam com
      // `invoice_id = NULL`.
      if (from <= 30 && to >= 31) {
        final hasFinancialEntriesTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name = 'financial_entries'",
        ).get();
        // Bancos legados muito antigos (pré-v3) ou fotografias parciais de
        // domínio nos testes podem não ter a tabela — aí não há o que migrar.
        if (hasFinancialEntriesTable.isNotEmpty) {
          await ensureColumn(financialEntries, financialEntries.invoiceId);
          await migrator.createIndex(idxFinancialEntriesInvoiceId);
        }
      }
    },
  );

  static QueryExecutor _openConnection() {
    return DatabaseConnection.delayed(
      Future(() async {
        return NativeDatabase.createBackgroundConnection(
          await resolveDatabaseFile(),
        );
      }),
    );
  }
}

Future<bool> isForeignKeyEnforcementEnabled(AppDatabase database) async {
  final row = await database.customSelect('PRAGMA foreign_keys').getSingle();
  return row.read<int>('foreign_keys') == 1;
}
