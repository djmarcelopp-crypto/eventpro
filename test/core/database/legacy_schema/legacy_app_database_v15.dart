import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'legacy_tables_v15.dart';

part 'legacy_app_database_v15.g.dart';

/// Frozen AppDatabase at schemaVersion 15 (PLAY 024 complete, pre
/// FASE 3 Orçamentos — sem revision/responsible/paymentTerms em quotes e
/// sem quote_revision_changes).
@DriftDatabase(
  tables: [
    LegacyClients,
    LegacyCatalogItems,
    LegacyCatalogPackageComponents,
    LegacyCompanyProfiles,
    LegacyQuotes,
    LegacyQuoteClientSnapshots,
    LegacyQuoteEventSnapshots,
    LegacyQuoteCompanySnapshots,
    LegacyQuoteLineItems,
    LegacyQuoteLinePackageComponents,
    LegacyQuoteStatusHistory,
    LegacyQuoteNumberSequences,
    LegacyAgendaBlocks,
    LegacyFinancialCategories,
    LegacyFinancialEntries,
    LegacyEquipmentCategories,
    LegacyEquipments,
    LegacyQuoteEquipmentItems,
    LegacyTeamRoles,
    LegacyTeamMembers,
    LegacyQuoteTeamMembers,
    LegacyVehicleTypes,
    LegacyVehicles,
    LegacyQuoteVehicles,
    LegacyContractTemplates,
    LegacyContracts,
    LegacyInvoices,
    LegacyInvoiceItems,
    LegacyUserFeedbacks,
    LegacyAgendaQuickNotes,
  ],
)
class LegacyAppDatabaseV15 extends _$LegacyAppDatabaseV15 {
  LegacyAppDatabaseV15(super.executor);

  factory LegacyAppDatabaseV15.forTesting(File file) {
    return LegacyAppDatabaseV15(NativeDatabase.createInBackground(file));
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
  );
}
