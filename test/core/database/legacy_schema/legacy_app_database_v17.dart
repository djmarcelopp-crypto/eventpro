import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'legacy_contract_clause_tables_v17.dart';

part 'legacy_app_database_v17.g.dart';

/// Frozen AppDatabase at schemaVersion 17 (CONTRATOS FASE 2 — cláusulas do
/// contrato + biblioteca de cláusulas, SEM `applicability`/`summary`).
///
/// Contém apenas o domínio de Contratos/Cláusulas (fotografia real das
/// definições v17) — suficiente para testar a migração v17 -> v18.
@DriftDatabase(
  tables: [
    LegacyQuotes,
    LegacyContractTemplates,
    LegacyContracts,
    LegacyContractClauseLibrary,
    LegacyContractClauses,
  ],
)
class LegacyAppDatabaseV17 extends _$LegacyAppDatabaseV17 {
  LegacyAppDatabaseV17(super.executor);

  factory LegacyAppDatabaseV17.forTesting(File file) {
    return LegacyAppDatabaseV17(NativeDatabase.createInBackground(file));
  }

  @override
  int get schemaVersion => 17;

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
