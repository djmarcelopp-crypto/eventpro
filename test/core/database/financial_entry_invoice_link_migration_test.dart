// FATURAMENTO → FINANCEIRO — RECEITA AUTOMÁTICA (v30 -> v31).
//
// A migração adiciona `financial_entries.invoice_id` (nullable — lançamentos
// manuais seguem sem fatura) e o índice único
// `idx_financial_entries_invoice_id`, que garante "1 fatura paga = 1 receita
// automática" no nível do banco. O histórico existente não é alterado: linhas
// pré-existentes ficam com `invoice_id = NULL`.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens/creates the raw v30 DB (does not run the real migrations).
class _RawV30User implements QueryExecutorUser {
  @override
  int get schemaVersion => 30;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v30 -> v31 (financial_entries.invoice_id)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_financial_invoice_link_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV30Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV30User());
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
      // financial_entries com a shape exata da v30: SEM invoice_id.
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
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        INSERT INTO financial_categories
          (id, name, kind, active, created_at)
        VALUES ('cat-1', 'Entrada Contratual', 'income', 1, 1)
      ''');
      await native.runCustom('''
        INSERT INTO invoices
          (id, quote_id, invoice_number, type, status, subtotal_cents,
           tax_cents, discount_cents, total_cents, notes, created_at,
           updated_at)
        VALUES ('inv-1', 'quote-legado', 'INV-2026-0002', 'service',
                'paid', 30000, 0, 0, 30000, '', 1, 1)
      ''');
      await native.runCustom('''
        INSERT INTO financial_entries
          (id, kind, description, amount_cents, date, category_id, status,
           created_at, updated_at)
        VALUES ('entry-legado', 'income', 'Entrada manual', 30000,
                '2026-09-03', 'cat-1', 'paid', 1, 1)
      ''');
      await native.runCustom('PRAGMA user_version = 30');
      await native.close();
    }

    test(
      'upgrading a genuine v30 database adds a nullable invoice_id column, '
      'keeps existing data untouched (invoice_id = NULL) and moves to v31',
      () async {
        await buildV30Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 31);
        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 31);

        final columns = await upgraded
            .customSelect('PRAGMA table_info(financial_entries)')
            .get();
        expect(columns.map((row) => row.data['name']), contains('invoice_id'));

        final rows = await upgraded.select(upgraded.financialEntries).get();
        expect(rows, hasLength(1));
        final entry = rows.single;
        expect(entry.id, 'entry-legado');
        expect(entry.amountCents, 30_000);
        expect(
          entry.invoiceId,
          isNull,
          reason: 'histórico pré-existente não é vinculado retroativamente',
        );

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');
      },
    );

    test(
      'the unique index idx_financial_entries_invoice_id is created',
      () async {
        await buildV30Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        final indexes = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND "
              "name = 'idx_financial_entries_invoice_id'",
            )
            .get();
        expect(indexes, hasLength(1));
      },
    );

    test('a paid invoice maps to at most one automatic revenue: the unique '
        'index rejects a second entry for the same invoice while manual '
        'entries (invoice_id = NULL) remain unrestricted', () async {
      await buildV30Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      Future<void> insertEntry({
        required String id,
        required String? invoiceId,
      }) {
        return upgraded
            .into(upgraded.financialEntries)
            .insert(
              FinancialEntriesCompanion.insert(
                id: id,
                kind: 'income',
                description: 'Receita',
                amountCents: 10_000,
                date: '2026-09-04',
                categoryId: 'cat-1',
                status: 'paid',
                invoiceId: Value(invoiceId),
                createdAt: 1,
                updatedAt: 1,
              ),
            );
      }

      // 1ª receita automática da fatura inv-1: ok.
      await insertEntry(id: 'entry-auto-1', invoiceId: 'inv-1');

      // 2ª receita para a MESMA fatura: viola o índice único.
      expect(
        () => insertEntry(id: 'entry-auto-2', invoiceId: 'inv-1'),
        throwsA(anything),
      );

      // Lançamentos manuais (sem fatura) continuam livres.
      await insertEntry(id: 'manual-1', invoiceId: null);
      await insertEntry(id: 'manual-2', invoiceId: null);

      // 1 legado (sem fatura) + 1 automático + 2 manuais — o duplicado
      // `entry-auto-2` foi rejeitado pelo índice único.
      final rows = await upgraded.select(upgraded.financialEntries).get();
      expect(rows, hasLength(4));
      expect(
        rows.map((row) => row.id),
        isNot(contains('entry-auto-2')),
      );
    });
  });
}
