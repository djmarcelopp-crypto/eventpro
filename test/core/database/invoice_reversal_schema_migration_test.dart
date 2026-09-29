// ESTORNO DE INVOICE PAGA (v31 -> v32).
//
// A migração é ADITIVA e preserva o histórico:
// 1. `invoices.reversed_at` (nullable) — quando o pagamento foi estornado;
// 2. `financial_entries.reverses_entry_id` (nullable) — vínculo do lançamento
//    compensatório de estorno com a receita automática original, com o índice
//    único `idx_financial_entries_reverses_entry` garantindo "1 receita
//    original = no máximo 1 estorno" no nível do banco (lançamentos comuns
//    seguem com NULL, sem restrição).
//
// Nenhum delete, nenhum backfill: linhas pré-existentes ficam com NULL.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens/creates the raw v31 DB (does not run the real migrations).
class _RawV31User implements QueryExecutorUser {
  @override
  int get schemaVersion => 31;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v31 -> v32 (estorno de invoice paga)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_invoice_reversal_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV31Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV31User());
      await native.runCustom('''
        CREATE TABLE financial_categories (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          kind TEXT NOT NULL,
          active INTEGER NOT NULL,
          created_at INTEGER NOT NULL
        )
      ''');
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
      // financial_entries com a shape exata da v31: com invoice_id + índice
      // único (receita automática 1:1), SEM reverses_entry_id ainda.
      await native.runCustom('''
        CREATE TABLE financial_entries (
          id TEXT NOT NULL PRIMARY KEY,
          kind TEXT NOT NULL,
          description TEXT NOT NULL,
          amount_cents INTEGER NOT NULL,
          date TEXT NOT NULL,
          category_id TEXT NOT NULL REFERENCES financial_categories(id)
            ON DELETE RESTRICT,
          status TEXT NOT NULL,
          paid_at INTEGER,
          notes TEXT,
          quote_id TEXT,
          invoice_id TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE UNIQUE INDEX idx_financial_entries_invoice_id
          ON financial_entries(invoice_id)
      ''');
      await native.runCustom('''
        INSERT INTO financial_categories
          (id, name, kind, active, created_at)
        VALUES ('cat-1', 'Entrada Contratual', 'income', 1, 1)
      ''');
      await native.runCustom('''
        INSERT INTO invoices
          (id, quote_id, invoice_number, type, status, issue_date, paid_at,
           subtotal_cents, tax_cents, discount_cents, total_cents, notes,
           created_at, updated_at)
        VALUES ('inv-1', 'quote-legado', 'INV-2026-0002', 'service',
                'paid', 1000, 2000, 30000, 0, 0, 30000, '', 1000, 2000)
      ''');
      await native.runCustom('''
        INSERT INTO financial_entries
          (id, kind, description, amount_cents, date, category_id, status,
           invoice_id, created_at, updated_at)
        VALUES ('entry-orig', 'income', 'Fatura INV-2026-0002', 30000,
                '2026-09-03', 'cat-1', 'paid', 'inv-1', 2000, 2000)
      ''');
      await native.runCustom('''
        INSERT INTO financial_entries
          (id, kind, description, amount_cents, date, category_id, status,
           created_at, updated_at)
        VALUES ('entry-manual', 'income', 'Entrada manual', 5000,
                '2026-09-03', 'cat-1', 'paid', 2000, 2000)
      ''');
      await native.runCustom('PRAGMA user_version = 31');
      await native.close();
    }

    test('upgrading a genuine v31 database adds reversed_at and '
        'reverses_entry_id as NULL, keeps all historical rows untouched and '
        'moves to v32', () async {
      await buildV31Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 34);
      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 34);

      final invoiceColumns = await upgraded
          .customSelect('PRAGMA table_info(invoices)')
          .get();
      expect(
        invoiceColumns.map((row) => row.data['name']),
        contains('reversed_at'),
      );

      final entryColumns = await upgraded
          .customSelect('PRAGMA table_info(financial_entries)')
          .get();
      expect(
        entryColumns.map((row) => row.data['name']),
        contains('reverses_entry_id'),
      );
      expect(
        entryColumns.map((row) => row.data['name']),
        contains('invoice_id'),
        reason: 'vínculo v31 preservado',
      );

      final invoices = await upgraded.select(upgraded.invoices).get();
      expect(invoices, hasLength(1));
      expect(invoices.single.reversedAt, isNull);
      expect(invoices.single.paidAt, 2000);

      final rows = await upgraded.select(upgraded.financialEntries).get();
      expect(rows, hasLength(2));
      final original = rows.firstWhere((row) => row.id == 'entry-orig');
      expect(original.amountCents, 30_000);
      expect(original.invoiceId, 'inv-1');
      expect(
        original.reversesEntryId,
        isNull,
        reason: 'histórico pré-existente não é alterado nem estornado',
      );
      final manual = rows.firstWhere((row) => row.id == 'entry-manual');
      expect(manual.reversesEntryId, isNull);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });

    test(
      'the unique index idx_financial_entries_reverses_entry is created',
      () async {
        await buildV31Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        final indexes = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND "
              "name = 'idx_financial_entries_reverses_entry'",
            )
            .get();
        expect(indexes, hasLength(1));
      },
    );

    test(
      'an original revenue maps to at most one reversal: the unique index '
      'rejects a second compensatory entry for the same original while '
      'regular entries (reverses_entry_id = NULL) remain unrestricted',
      () async {
        await buildV31Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        Future<void> insertEntry({
          required String id,
          String? reversesEntryId,
        }) {
          return upgraded
              .into(upgraded.financialEntries)
              .insert(
                FinancialEntriesCompanion.insert(
                  id: id,
                  kind: 'expense',
                  description: 'Estorno da fatura INV-2026-0002',
                  amountCents: 30_000,
                  date: '2026-09-04',
                  categoryId: 'cat-1',
                  status: 'paid',
                  reversesEntryId: Value(reversesEntryId),
                  createdAt: 1,
                  updatedAt: 1,
                ),
              );
        }

        // 1º estorno da receita entry-orig: ok.
        await insertEntry(id: 'estorno-1', reversesEntryId: 'entry-orig');

        // 2º estorno para a MESMA receita: viola o índice único.
        expect(
          () => insertEntry(id: 'estorno-2', reversesEntryId: 'entry-orig'),
          throwsA(anything),
        );

        // Lançamentos comuns (sem estorno) continuam livres.
        await insertEntry(id: 'comum-1', reversesEntryId: null);
        await insertEntry(id: 'comum-2', reversesEntryId: null);

        // 2 legados + 1 estorno + 2 comuns — o duplicado foi rejeitado.
        final rows = await upgraded.select(upgraded.financialEntries).get();
        expect(rows, hasLength(5));
        expect(rows.map((row) => row.id), isNot(contains('estorno-2')));
      },
    );
  });
}
