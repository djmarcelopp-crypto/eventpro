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
part 'daos/contracts_dao.dart';
part 'daos/invoices_dao.dart';
part 'daos/invoice_items_dao.dart';
part 'daos/user_feedbacks_dao.dart';
part 'daos/agenda_quick_notes_dao.dart';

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
    Contracts,
    Invoices,
    InvoiceItems,
    UserFeedbacks,
    AgendaQuickNotes,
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
    ContractsDao,
    InvoicesDao,
    InvoiceItemsDao,
    UserFeedbacksDao,
    AgendaQuickNotesDao,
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
  int get schemaVersion => 15;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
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
        await migrator.addColumn(financialEntries, financialEntries.quoteId);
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
        await migrator.addColumn(agendaQuickNotes, agendaQuickNotes.dayKey);
      }
    },
  );

  static QueryExecutor _openConnection() {
    return DatabaseConnection.delayed(Future(() async {
      return NativeDatabase.createBackgroundConnection(
        await resolveDatabaseFile(),
      );
    }));
  }
}

Future<bool> isForeignKeyEnforcementEnabled(AppDatabase database) async {
  final row = await database.customSelect('PRAGMA foreign_keys').getSingle();
  return row.read<int>('foreign_keys') == 1;
}
