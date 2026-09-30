// DADOS DO EVENTO (v32 -> v33).
//
// A migração é ADITIVA e preserva o histórico:
// 1. `quote_event_snapshots.honoree_name` (nullable) — origem do dado;
// 2. `contract_event_snapshots` (1:1 com o contrato) — fotografia dos dados do
//    evento tirada na criação do contrato;
// 3. backfill dos contratos existentes a partir do orçamento de origem, com
//    `frozen_at = COALESCE(generated_at, created_at)`.
//
// Nenhum delete e nenhuma alteração de dado pré-existente. O backfill é
// idempotente (`INSERT OR IGNORE`) e NUNCA sobrescreve um snapshot já gravado —
// essencial porque, a partir da v33, o snapshot é imutável.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre/cria o banco cru na v32 (não roda as migrações reais).
class _RawV32User implements QueryExecutorUser {
  @override
  int get schemaVersion => 32;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v32 -> v33 (dados do evento)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_contract_event_snapshot_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    /// Cria um banco v32 mínimo, porém representativo: sem `honoree_name` em
    /// `quote_event_snapshots` e sem `contract_event_snapshots`.
    Future<void> buildV32Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV32User());
      await native.runCustom('''
        CREATE TABLE quotes (
          id TEXT NOT NULL PRIMARY KEY,
          number TEXT NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE quote_event_snapshots (
          quote_id TEXT NOT NULL PRIMARY KEY,
          name TEXT,
          type TEXT,
          event_date TEXT,
          start_time TEXT,
          end_time TEXT,
          venue_name TEXT,
          address_summary TEXT,
          guest_count INTEGER
        )
      ''');
      await native.runCustom('''
        CREATE TABLE contracts (
          id TEXT NOT NULL PRIMARY KEY,
          quote_id TEXT NOT NULL,
          contract_number TEXT NOT NULL,
          status TEXT NOT NULL,
          generated_at INTEGER,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          notes TEXT NOT NULL
        )
      ''');

      // Três orçamentos: A com evento + contrato GERADO (tem generated_at),
      // B com evento + contrato sem geração (fallback para created_at) e
      // C sem snapshot de evento (contrato órfão de evento).
      await native.runCustom('INSERT INTO quotes (id, number) VALUES (?, ?)', [
        'quote-a',
        'ORC-1',
      ]);
      await native.runCustom('INSERT INTO quotes (id, number) VALUES (?, ?)', [
        'quote-b',
        'ORC-2',
      ]);
      await native.runCustom('INSERT INTO quotes (id, number) VALUES (?, ?)', [
        'quote-c',
        'ORC-3',
      ]);

      await native.runCustom(
        'INSERT INTO quote_event_snapshots '
        '(quote_id, name, type, event_date, start_time, end_time, venue_name, '
        'address_summary, guest_count) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'quote-a',
          '15 Anos',
          'Baile de Debutantes',
          '2026-11-15',
          '20:00',
          '02:00',
          'Espaço Aurora',
          'Av. Central, 100',
          180,
        ],
      );
      await native.runCustom(
        'INSERT INTO quote_event_snapshots '
        '(quote_id, name, type, event_date, venue_name) VALUES (?, ?, ?, ?, ?)',
        ['quote-b', 'Casamento', 'Casamento', '2026-12-05', 'Sítio das Flores'],
      );

      await native.runCustom(
        'INSERT INTO contracts '
        '(id, quote_id, contract_number, status, generated_at, created_at, '
        'updated_at, notes) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'ctr-a',
          'quote-a',
          'CTR-2026-0001',
          'generated',
          1700000000000, // generated_at presente
          1690000000000,
          1700000000000,
          '',
        ],
      );
      await native.runCustom(
        'INSERT INTO contracts '
        '(id, quote_id, contract_number, status, created_at, updated_at, '
        'notes) VALUES (?, ?, ?, ?, ?, ?, ?)',
        ['ctr-b', 'quote-b', 'CTR-2026-0002', 'draft', 1695000000000, 1695000000000, ''],
      );
      await native.runCustom(
        'INSERT INTO contracts '
        '(id, quote_id, contract_number, status, created_at, updated_at, '
        'notes) VALUES (?, ?, ?, ?, ?, ?, ?)',
        ['ctr-c', 'quote-c', 'CTR-2026-0003', 'draft', 1699000000000, 1699000000000, ''],
      );

      await native.runCustom('PRAGMA user_version = 32');
      await native.close();
    }

    test(
      'upgrading a genuine v32 database adds honoree_name, creates '
      'contract_event_snapshots and lands on the current schema version',
      () async {
        await buildV32Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 35);
        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 35);

        final eventColumns = await upgraded
            .customSelect('PRAGMA table_info(quote_event_snapshots)')
            .get();
        expect(
          eventColumns.map((row) => row.data['name']),
          contains('honoree_name'),
        );

        final snapshotColumns = await upgraded
            .customSelect('PRAGMA table_info(contract_event_snapshots)')
            .get();
        expect(
          snapshotColumns.map((row) => row.data['name']),
          containsAll(<String>[
            'contract_id',
            'name',
            'type',
            'event_date',
            'start_time',
            'end_time',
            'venue_name',
            'address_summary',
            'guest_count',
            'honoree_name',
            'frozen_at',
          ]),
        );

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.read<String>('integrity_check'), 'ok');
      },
    );

    test(
      'backfill copies the current event data of each contract quote and '
      'uses generated_at, falling back to created_at',
      () async {
        await buildV32Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        final rows = await upgraded
            .select(upgraded.contractEventSnapshots)
            .get();
        // ctr-c fica fora: o orçamento dele não tem snapshot de evento.
        expect(rows, hasLength(2));
        expect(rows.map((row) => row.contractId).toList()..sort(), [
          'ctr-a',
          'ctr-b',
        ]);

        final a = rows.firstWhere((row) => row.contractId == 'ctr-a');
        expect(a.name, '15 Anos');
        expect(a.type, 'Baile de Debutantes');
        expect(a.eventDate, '2026-11-15');
        expect(a.startTime, '20:00');
        expect(a.endTime, '02:00');
        expect(a.venueName, 'Espaço Aurora');
        expect(a.addressSummary, 'Av. Central, 100');
        expect(a.guestCount, 180);
        expect(
          a.frozenAt,
          1700000000000,
          reason: 'generated_at tem precedência',
        );
        expect(
          a.honoreeName,
          isNull,
          reason: 'a coluna nasce NULL — o dado é preenchido pelo usuário',
        );

        final b = rows.firstWhere((row) => row.contractId == 'ctr-b');
        expect(b.name, 'Casamento');
        expect(b.guestCount, isNull);
        expect(
          b.frozenAt,
          1695000000000,
          reason: 'sem generated_at, usa created_at',
        );
      },
    );

    test(
      'contract whose quote has no event snapshot gets no backfilled row '
      'and does not fail the migration',
      () async {
        await buildV32Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        final rows = await upgraded
            .select(upgraded.contractEventSnapshots)
            .get();
        expect(rows.where((row) => row.contractId == 'ctr-c'), isEmpty);

        // Os contratos originais permanecem intactos.
        final contracts = await upgraded.select(upgraded.contracts).get();
        expect(contracts, hasLength(3));
      },
    );

    test(
      're-opening the database is a no-op and never overwrites an '
      'already frozen snapshot',
      () async {
        await buildV32Database();

        final first = AppDatabase.forTesting(dbFile);
        await first.customStatement(
          "UPDATE contract_event_snapshots SET name = 'CURADO NA MAO' "
          "WHERE contract_id = 'ctr-a'",
        );
        await first.close();

        final second = AppDatabase.forTesting(dbFile);
        addTearDown(second.close);

        final rows = await second.select(second.contractEventSnapshots).get();
        expect(
          rows,
          hasLength(2),
          reason: 'o backfill não duplica linhas em re-execução',
        );
        expect(
          rows.firstWhere((row) => row.contractId == 'ctr-a').name,
          'CURADO NA MAO',
          reason: 'snapshot já gravado nunca é sobrescrito pelo backfill',
        );
      },
    );

    test(
      'honoree_name persists on the quote event snapshot after the migration',
      () async {
        await buildV32Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        await upgraded.customStatement(
          "UPDATE quote_event_snapshots SET honoree_name = 'Maria Vitória' "
          "WHERE quote_id = 'quote-a'",
        );

        final row = await (upgraded.select(
          upgraded.quoteEventSnapshots,
        )..where((table) => table.quoteId.equals('quote-a'))).getSingle();
        expect(row.honoreeName, 'Maria Vitória');
      },
    );
  });
}
