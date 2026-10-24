// RECIBOS DO FINANCEIRO (v37 -> v38).
//
// A migração é ESTRITAMENTE ADITIVA: cria três tabelas novas e não toca em
// nenhuma tabela, coluna ou linha existente.
//
// 1. `financial_receipts` — o documento (snapshot + número único);
// 2. `financial_receipt_issues` — histórico de emissões (1ª via, 2ª via…);
// 3. `financial_receipt_number_sequences` — sequência anual monotônica.
//
// Nenhum backfill: recibos antigos nunca existiram, então a migração não
// inventa documentos retroativos.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre/cria o banco bruto na v37 (sem rodar as migrations reais).
class _RawV37User implements QueryExecutorUser {
  @override
  int get schemaVersion => 37;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v37 -> v38 (recibos do financeiro)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_financial_receipt_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV37Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV37User());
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
          reverses_entry_id TEXT,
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
        INSERT INTO financial_entries
          (id, kind, description, amount_cents, date, category_id, status,
           paid_at, created_at, updated_at)
        VALUES ('entry-legado', 'income', 'Evento legado', 123456,
                '2026-09-03', 'cat-1', 'paid', 2000, 2000, 2000)
      ''');
      await native.runCustom('PRAGMA user_version = 37');
      await native.close();
    }

    test('creating the three receipt tables keeps every existing row '
        'untouched and moves the database to v38', () async {
      await buildV37Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 38);
      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 38);

      final tables = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name LIKE 'financial_receipt%'",
          )
          .get();
      final tableNames = tables.map((row) => row.read<String>('name')).toSet();
      expect(
        tableNames,
        containsAll(<String>[
          'financial_receipts',
          'financial_receipt_issues',
          'financial_receipt_number_sequences',
        ]),
      );

      // Nenhum recibo inventado para o lançamento legado.
      final receipts = await upgraded.select(upgraded.financialReceipts).get();
      expect(receipts, isEmpty);
      final issues = await upgraded
          .select(upgraded.financialReceiptIssues)
          .get();
      expect(issues, isEmpty);
      final sequences = await upgraded
          .select(upgraded.financialReceiptNumberSequences)
          .get();
      expect(sequences, isEmpty);

      // O lançamento existente continua exatamente como estava.
      final entries = await upgraded.select(upgraded.financialEntries).get();
      expect(entries, hasLength(1));
      expect(entries.single.id, 'entry-legado');
      expect(entries.single.amountCents, 123456);
      expect(entries.single.status, 'paid');
      expect(entries.single.paidAt, 2000);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });

    test('running the migration again is idempotent', () async {
      await buildV37Database();

      final first = AppDatabase.forTesting(dbFile);
      await first.customSelect('SELECT 1').getSingle();
      await first.close();

      final second = AppDatabase.forTesting(dbFile);
      addTearDown(second.close);

      final version = await second
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 38);
      expect(await second.select(second.financialReceipts).get(), isEmpty);
    });

    test('the receipt tables enforce the documented constraints', () async {
      await buildV37Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      await upgraded
          .into(upgraded.financialReceipts)
          .insert(
            FinancialReceiptsCompanion.insert(
              id: 'receipt-1',
              entryId: 'entry-legado',
              number: 'REC-2026-0001',
              year: 2026,
              sequence: 1,
              status: 'issued',
              copyCount: const Value(1),
              receivedAmountCents: 50000,
              entryAmountCents: 123456,
              remainingAmountCents: 73456,
              providerName: 'OPPER PRO',
              payerName: 'Cliente Legado',
              serviceDescription: 'Evento legado',
              issuedAt: 2000,
              issuedDate: '2026-10-23',
              lastIssuedAt: 2000,
              createdAt: 2000,
              updatedAt: 2000,
            ),
          );

      // Número único e monotônico por ano.
      expect(
        () => upgraded
            .into(upgraded.financialReceipts)
            .insert(
              FinancialReceiptsCompanion.insert(
                id: 'receipt-2',
                entryId: 'entry-legado',
                number: 'REC-2026-0001',
                year: 2026,
                sequence: 2,
                status: 'issued',
                copyCount: const Value(1),
                receivedAmountCents: 10000,
                entryAmountCents: 123456,
                remainingAmountCents: 63456,
                providerName: 'OPPER PRO',
                payerName: 'Cliente Legado',
                serviceDescription: 'Evento legado',
                issuedAt: 3000,
                issuedDate: '2026-10-23',
                lastIssuedAt: 3000,
                createdAt: 3000,
                updatedAt: 3000,
              ),
            ),
        throwsA(anything),
      );

      // Sequência primária por ano.
      await upgraded
          .into(upgraded.financialReceiptNumberSequences)
          .insert(
            FinancialReceiptNumberSequencesCompanion.insert(
              year: const Value(2026),
              lastSequence: 1,
            ),
          );
      expect(
        () => upgraded
            .into(upgraded.financialReceiptNumberSequences)
            .insert(
              FinancialReceiptNumberSequencesCompanion.insert(
                year: const Value(2026),
                lastSequence: 2,
              ),
            ),
        throwsA(anything),
      );

      // Histórico de vias vincula ao recibo.
      await upgraded
          .into(upgraded.financialReceiptIssues)
          .insert(
            FinancialReceiptIssuesCompanion.insert(
              id: 'issue-1',
              receiptId: 'receipt-1',
              copyNumber: 1,
              issuedAt: 2000,
              issuedDate: '2026-10-23',
            ),
          );
      final issues = await upgraded
          .select(upgraded.financialReceiptIssues)
          .get();
      expect(issues, hasLength(1));
      expect(issues.single.copyNumber, 1);
    });
  });
}
