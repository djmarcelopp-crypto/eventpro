// CONTRATOS FASE 3 — testa a migração real de schema v17 -> v18 contra um
// banco SQLite genuíno, criado a partir das definições congeladas em
// test/core/database/legacy_schema/legacy_contract_clause_tables_v17.dart
// (fotografia real do schema pré-FASE 3: contract_clause_library sem
// `applicability` e sem `summary`).
//
// Fluxo: grava dados usando o schema legado (v17) -> fecha -> reabre o MESMO
// arquivo com o AppDatabase atual (v18) -> onUpgrade adiciona `applicability`
// (default 'todos') e `summary` (nullable) em contract_clause_library ->
// valida que nenhum dado anterior foi perdido e que os campos novos aceitam
// registros.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'legacy_schema/legacy_app_database_v17.dart';

void main() {
  group('schema migration v17 -> v18 (clause library applicability/summary)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_clause_library_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'upgrading a genuine v17 database adds applicability/summary columns and '
      'preserves all existing clause data',
      () async {
        final legacy = LegacyAppDatabaseV17.forTesting(dbFile);
        await legacy.batch((batch) {
          batch.insert(
            legacy.legacyQuotes,
            LegacyQuotesCompanion.insert(
              id: 'quote-v17',
              number: 'ORC-2026-0001',
              status: 'draft',
              subtotalCents: 50_000,
              discountCents: 0,
              freightCents: 0,
              totalCents: 50_000,
              revision: const Value(2),
              responsibleName: const Value('Marcelo'),
              paymentTerms: const Value('50% entrada'),
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
          batch.insert(
            legacy.legacyContractTemplates,
            LegacyContractTemplatesCompanion.insert(
              id: 'tpl-v17',
              name: 'Padrão',
              description: const Value('Modelo padrão'),
              active: true,
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
          batch.insert(
            legacy.legacyContracts,
            LegacyContractsCompanion.insert(
              id: 'ctr-v17',
              quoteId: 'quote-v17',
              templateId: const Value('tpl-v17'),
              contractNumber: 'CTR-2026-0001',
              status: 'draft',
              notes: '',
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
          batch.insert(
            legacy.legacyContractClauseLibrary,
            LegacyContractClauseLibraryCompanion.insert(
              id: 'lib-v17-1',
              title: 'OBJETO DO CONTRATO',
              content: 'Texto legado da cláusula de objeto.',
              active: const Value(true),
              position: 0,
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
          batch.insert(
            legacy.legacyContractClauseLibrary,
            LegacyContractClauseLibraryCompanion.insert(
              id: 'lib-v17-2',
              title: 'CANCELAMENTO',
              content: 'Regras legadas de cancelamento.',
              active: const Value(false),
              position: 1,
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
          batch.insert(
            legacy.legacyContractClauses,
            LegacyContractClausesCompanion.insert(
              id: 'cl-v17',
              contractId: 'ctr-v17',
              sourceLibraryId: const Value('lib-v17-1'),
              position: 1,
              title: 'OBJETO DO CONTRATO',
              content: 'Cópia legada no contrato.',
              editedFromLibrary: const Value(true),
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
        });
        expect(legacy.schemaVersion, 17);
        await legacy.close();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 35);

        // As 2 colunas novas existem em contract_clause_library.
        final libraryColumns = await upgraded
            .customSelect('PRAGMA table_info(contract_clause_library)')
            .get();
        final libraryColumnNames = libraryColumns
            .map((row) => row.data['name'])
            .toList();
        expect(libraryColumnNames, contains('applicability'));
        expect(libraryColumnNames, contains('summary'));

        // Dados legados preservados intactos (incluindo o contrato e a cláusula
        // copiada, com origem na biblioteca).
        expect(
          await upgraded.select(upgraded.contractClauseLibrary).get(),
          hasLength(2),
        );
        final legacyItem = await (upgraded.select(
          upgraded.contractClauseLibrary,
        )..where((row) => row.id.equals('lib-v17-1'))).getSingle();
        expect(legacyItem.title, 'OBJETO DO CONTRATO');
        expect(legacyItem.content, 'Texto legado da cláusula de objeto.');
        expect(legacyItem.active, isTrue);
        expect(legacyItem.position, 0);
        // Itens legados ganham aplicabilidade 'todos' (default da migração) e
        // resumo nulo.
        expect(legacyItem.applicability, 'todos');
        expect(legacyItem.summary, isNull);

        final contract = await (upgraded.select(
          upgraded.contracts,
        )..where((row) => row.id.equals('ctr-v17'))).getSingle();
        expect(contract.contractNumber, 'CTR-2026-0001');

        final clause = await (upgraded.select(
          upgraded.contractClauses,
        )..where((row) => row.id.equals('cl-v17'))).getSingle();
        expect(clause.sourceLibraryId, 'lib-v17-1');
        expect(clause.content, 'Cópia legada no contrato.');

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');

        // A biblioteca aceita registros novos com os campos novos.
        await upgraded
            .into(upgraded.contractClauseLibrary)
            .insert(
              ContractClauseLibraryCompanion.insert(
                id: 'lib-post-migration',
                title: 'FORO',
                content: 'Foro competente.',
                applicability: const Value('casamento'),
                summary: const Value('Foro de eleição.'),
                active: const Value(true),
                position: 2,
                createdAt: 1_700_000_000_000,
                updatedAt: 1_700_000_000_000,
              ),
            );
        final newItem = await upgraded
            .select(upgraded.contractClauseLibrary)
            .get()
            .then(
              (rows) =>
                  rows.singleWhere((row) => row.id == 'lib-post-migration'),
            );
        expect(newItem.applicability, 'casamento');
        expect(newItem.summary, 'Foro de eleição.');
      },
    );
  });
}
