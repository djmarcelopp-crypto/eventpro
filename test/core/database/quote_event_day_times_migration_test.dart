// v35 -> v36: HORÁRIOS POR DIA EM EVENTO MULTI-DIA.
//
// Migração puramente ADITIVA e sem backfill:
// 1. `quote_event_snapshots.day_times_mode` (nullable, TEXT);
// 2. `contract_event_snapshots.day_times_mode` (nullable, TEXT);
// 3. tabela `quote_event_day_times` (horário próprio por dia);
// 4. tabela `contract_event_day_times` (idem, congelada).
//
// Por que SEM backfill: `day_times_mode` nasce NULL e NULL é *o* valor correto
// para todo registro existente — significa "intervalo contínuo", que é
// exatamente como todo orçamento e todo contrato já se comportam. As tabelas
// filhas nascem VAZIAS, e vazio significa "cada dia usa o par global", de modo
// que nenhum evento ganha horário novo por acidente. Nenhum UPDATE, DELETE ou
// reordenação é executado: todo registro histórico continua renderizando o
// mesmo horário único de antes.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre/cria o banco cru na v35 (não roda as migrações reais).
class _RawV35User implements QueryExecutorUser {
  @override
  int get schemaVersion => 35;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v35 -> v36 (horários por dia)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_quote_event_day_times_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    /// Nomes das colunas de [table] via PRAGMA — prova presença E ausência de
    /// duplicação após reabertura.
    Future<List<String>> columnNames(AppDatabase db, String table) async {
      final rows = await db.customSelect('PRAGMA table_info($table)').get();
      return rows.map((row) => row.read<String>('name')).toList();
    }

    Future<List<String>> tableNames(AppDatabase db) async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table'",
          )
          .get();
      return rows.map((row) => row.read<String>('name')).toList();
    }

    /// Cria um banco v35 representativo com histórico REAL: um orçamento de um
    /// único dia, com horário global único, e um contrato com a fotografia
    /// congelada desse evento. É o estado de todo o parque instalado — e é o
    /// que a v36 não pode tocar.
    Future<void> buildV35Database({
      bool withQuoteEventSnapshots = true,
      bool withContractEventSnapshots = true,
    }) async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV35User());

      await native.runCustom('''
        CREATE TABLE quotes (
          id TEXT NOT NULL PRIMARY KEY,
          number TEXT NOT NULL,
          status TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          guarantees TEXT,
          event_end_date TEXT
        )
      ''');
      await native.runCustom(
        'INSERT INTO quotes (id, number, status, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?)',
        ['quote-legacy', 'ORC-2026-0001', 'approved', 1, 1],
      );

      await native.runCustom('''
        CREATE TABLE contracts (
          id TEXT NOT NULL PRIMARY KEY,
          quote_id TEXT NOT NULL,
          contract_number TEXT NOT NULL,
          status TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          notes TEXT NOT NULL
        )
      ''');
      await native.runCustom(
        'INSERT INTO contracts (id, quote_id, contract_number, status, '
        'created_at, updated_at, notes) VALUES (?, ?, ?, ?, ?, ?, ?)',
        ['contract-legacy', 'quote-legacy', 'CT-2026-0001', 'draft', 1, 1, ''],
      );

      if (withQuoteEventSnapshots) {
        await native.runCustom('''
          CREATE TABLE quote_event_snapshots (
            quote_id TEXT NOT NULL PRIMARY KEY,
            name TEXT,
            type TEXT,
            event_date TEXT,
            event_end_date TEXT,
            start_time TEXT,
            end_time TEXT,
            venue_name TEXT,
            address_summary TEXT,
            guest_count INTEGER,
            honoree_name TEXT
          )
        ''');
        // Evento de UM dia com horário global — o registro histórico típico.
        // `event_end_date` nula: não existe "faixa" e o horário é único.
        await native.runCustom(
          'INSERT INTO quote_event_snapshots '
          '(quote_id, name, event_date, start_time, end_time) '
          'VALUES (?, ?, ?, ?, ?)',
          ['quote-legacy', 'Casamento Aurora', '2026-11-07', '18:00', '02:00'],
        );
      }

      if (withContractEventSnapshots) {
        await native.runCustom('''
          CREATE TABLE contract_event_snapshots (
            contract_id TEXT NOT NULL PRIMARY KEY,
            name TEXT,
            type TEXT,
            event_date TEXT,
            event_end_date TEXT,
            start_time TEXT,
            end_time TEXT,
            venue_name TEXT,
            address_summary TEXT,
            guest_count INTEGER,
            honoree_name TEXT,
            frozen_at INTEGER NOT NULL
          )
        ''');
        await native.runCustom(
          'INSERT INTO contract_event_snapshots '
          '(contract_id, name, event_date, start_time, end_time, frozen_at) '
          'VALUES (?, ?, ?, ?, ?, ?)',
          [
            'contract-legacy',
            'Casamento Aurora',
            '2026-11-07',
            '18:00',
            '02:00',
            1,
          ],
        );
      }

      await native.runCustom('PRAGMA user_version = 35');
      await native.close();
    }

    test(
      'upgrading a genuine v35 database adds day_times_mode and both day-time '
      'tables, and moves to v36',
      () async {
        await buildV35Database();

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        expect(db.schemaVersion, 36);
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 36);

        expect(
          await columnNames(db, 'quote_event_snapshots'),
          contains('day_times_mode'),
        );
        expect(
          await columnNames(db, 'contract_event_snapshots'),
          contains('day_times_mode'),
        );

        final tables = await tableNames(db);
        expect(tables, contains('quote_event_day_times'));
        expect(tables, contains('contract_event_day_times'));

        // Aditiva: as colunas do evento continuam onde estavam.
        expect(
          await columnNames(db, 'quote_event_snapshots'),
          contains('event_end_date'),
        );
        expect(
          await columnNames(db, 'quote_event_snapshots'),
          contains('start_time'),
        );

        final integrity = await db
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.read<String>('integrity_check'), 'ok');
      },
    );

    test('legacy snapshots keep their values and day_times_mode stays NULL', () async {
      await buildV35Database();

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      final quoteRow = await db
          .customSelect(
            'SELECT name, event_date, event_end_date, start_time, end_time, '
            'day_times_mode FROM quote_event_snapshots',
          )
          .getSingle();

      expect(quoteRow.read<String>('name'), 'Casamento Aurora');
      expect(quoteRow.read<String>('event_date'), '2026-11-07');
      expect(
        quoteRow.read<String>('start_time'),
        '18:00',
        reason: 'o horário global histórico não pode ser tocado',
      );
      expect(
        quoteRow.read<String?>('day_times_mode'),
        isNull,
        reason:
            'sem backfill: modo nulo significa "intervalo contínuo", que é '
            'exatamente como este orçamento já se comportava',
      );

      final contractRow = await db
          .customSelect(
            'SELECT name, start_time, day_times_mode '
            'FROM contract_event_snapshots',
          )
          .getSingle();

      expect(contractRow.read<String>('name'), 'Casamento Aurora');
      expect(contractRow.read<String>('start_time'), '18:00');
      expect(
        contractRow.read<String?>('day_times_mode'),
        isNull,
        reason: 'a fotografia congelada continua idêntica ao que foi gravado',
      );
    });

    test('both day-time tables start EMPTY (no synthetic rows)', () async {
      await buildV35Database();

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      final quoteDayTimes = await db
          .customSelect('SELECT COUNT(*) AS total FROM quote_event_day_times')
          .getSingle();
      final contractDayTimes = await db
          .customSelect(
            'SELECT COUNT(*) AS total FROM contract_event_day_times',
          )
          .getSingle();

      expect(quoteDayTimes.read<int>('total'), 0);
      expect(
        contractDayTimes.read<int>('total'),
        0,
        reason:
            'nenhuma linha sintética: vazio significa "cada dia usa o par '
            'global", e inventar linhas daria horário próprio onde não havia',
      );
    });

    test('reopening an already-migrated database is a no-op', () async {
      await buildV35Database();

      final first = AppDatabase.forTesting(dbFile);
      await first.close();

      final second = AppDatabase.forTesting(dbFile);
      addTearDown(second.close);

      final quoteColumns = await columnNames(second, 'quote_event_snapshots');
      expect(
        quoteColumns.where((name) => name == 'day_times_mode'),
        hasLength(1),
        reason: 'reabrir não pode duplicar a coluna',
      );

      final tables = await tableNames(second);
      expect(
        tables.where((name) => name == 'quote_event_day_times'),
        hasLength(1),
        reason: 'reabrir não pode duplicar a tabela',
      );
      expect(
        tables.where((name) => name == 'contract_event_day_times'),
        hasLength(1),
      );

      final version = await second
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 36);
    });

    test('a database without the event-snapshot tables still migrates '
        '(table-existence guards)', () async {
      await buildV35Database(
        withQuoteEventSnapshots: false,
        withContractEventSnapshots: false,
      );

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      // Sem as guardas, `addColumn` sobre tabela inexistente falharia com
      // "no such table" e abortaria o `onUpgrade`, travando TODO acesso ao
      // banco no bootstrap — a regressão já exposta no CP-1.
      expect(db.schemaVersion, 36);

      final integrity = await db
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.read<String>('integrity_check'), 'ok');
    });

    test('the day-time tables are not created without their parent table', () async {
      // Sem `quotes`/`contracts` não há raiz para a chave estrangeira: criar a
      // filha deixaria uma tabela órfã apontando para o nada.
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV35User());
      await native.runCustom('PRAGMA user_version = 35');
      await native.close();

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      expect(db.schemaVersion, 36);
      final tables = await tableNames(db);
      expect(tables, isNot(contains('quote_event_day_times')));
      expect(tables, isNot(contains('contract_event_day_times')));
    });
  });
}
