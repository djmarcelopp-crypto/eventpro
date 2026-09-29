// FATURAMENTO — SEQUÊNCIA DE NÚMEROS (v29 -> v30).
//
// A migração cria a tabela `invoice_number_sequences` e a inicializa a partir
// das faturas AUTO numeradas (`INV-YYYY-####`) já existentes, garantindo que a
// próxima reserva nunca reutilize um número usado antes da migração.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens/creates the raw v29 DB (does not run the real migrations).
class _RawV29User implements QueryExecutorUser {
  @override
  int get schemaVersion => 29;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v29 -> v30 (invoice_number_sequences)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_invoice_seq_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV29Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV29User());
      await native.runCustom('''
        CREATE TABLE invoices (
          id TEXT NOT NULL PRIMARY KEY,
          quote_id TEXT NOT NULL,
          invoice_number TEXT NOT NULL,
          type TEXT NOT NULL,
          status TEXT NOT NULL,
          issue_date INTEGER,
          due_date INTEGER,
          paid_at INTEGER,
          subtotal_cents INTEGER NOT NULL,
          tax_cents INTEGER NOT NULL,
          discount_cents INTEGER NOT NULL,
          total_cents INTEGER NOT NULL,
          notes TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        INSERT INTO invoices
          (id, quote_id, invoice_number, type, status, subtotal_cents,
           tax_cents, discount_cents, total_cents, notes, created_at, updated_at)
        VALUES
          ('inv-0003', 'q1', 'INV-2026-0003', 'service', 'cancelled', 100, 0, 0, 100, '', 1, 1),
          ('inv-0009', 'q1', 'INV-2026-0009', 'service', 'draft', 200, 0, 0, 200, '', 1, 1),
          ('inv-manual', 'q1', 'INV-CUSTOM', 'service', 'cancelled', 50, 0, 0, 50, '', 1, 1)
      ''');
      await native.runCustom('PRAGMA user_version = 29');
      await native.close();
    }

    test('upgrading a genuine v29 database creates the sequence table and '
        'backfills the watermark without reuse', () async {
      await buildV29Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 34);

      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 34);

      // Table exists after migration.
      final tables = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name = 'invoice_number_sequences'",
          )
          .get();
      expect(tables, isNotEmpty);

      final dao = upgraded.invoiceNumberSequencesDao;
      // Watermark backfilled from the highest auto number (0009), ignoring
      // the non-conforming INV-CUSTOM.
      expect(await dao.lastSequenceFor(2026), 9);

      // Continuity: the next invoice is 0010, never back to an old number.
      expect(await dao.reserveNext(2026), 10);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });
  });
}
