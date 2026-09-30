// v34 -> v35: DATA FINAL DO EVENTO NO LOTE OPERACIONAL.
//
// Migração puramente ADITIVA e sem backfill:
// `operational_lots.event_end_date` (nullable, INTEGER / UTC millis).
//
// Por que SEM backfill: `event_end_date` nasce NULL e NULL é *o* valor correto
// para todo lote já existente — nenhum deles foi criado a partir de um evento
// multi-dia, porque o conceito não existia antes da v35. Preencher um segundo
// dia aqui inventaria dado histórico. Nenhum UPDATE, DELETE ou reordenação é
// executado: lotes existentes seguem renderizando uma única data.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre/cria o banco cru na v34 (não roda as migrações reais).
class _RawV34User implements QueryExecutorUser {
  @override
  int get schemaVersion => 34;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v34 -> v35 (data final no lote operacional)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_operational_lot_event_end_date_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    /// Nomes das colunas de [table] via PRAGMA — prova presença e AUSÊNCIA DE
    /// DUPLICAÇÃO após reabertura.
    Future<List<String>> columnNames(AppDatabase db, String table) async {
      final rows = await db.customSelect('PRAGMA table_info($table)').get();
      return rows.map((row) => row.read<String>('name')).toList();
    }

    /// Cria um banco v34 representativo: `operational_lots` JÁ existe (criada na
    /// v25) e JÁ está populada com um lote real, mas SEM `event_end_date`.
    /// `quotes` existe porque `operational_lots.quote_id` a referencia — a
    /// tabela é necessária para o schema físico, ainda que o teste não a leia.
    Future<void> buildV34Database({
      bool withOperationalLotsTable = true,
    }) async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV34User());

      await native.runCustom('''
        CREATE TABLE quotes (
          id TEXT NOT NULL PRIMARY KEY,
          number TEXT NOT NULL,
          status TEXT NOT NULL,
          subtotal_cents INTEGER NOT NULL,
          discount_cents INTEGER NOT NULL,
          freight_cents INTEGER NOT NULL,
          total_cents INTEGER NOT NULL,
          valid_until TEXT,
          notes TEXT,
          internal_notes TEXT,
          revision INTEGER NOT NULL DEFAULT 1,
          responsible_name TEXT,
          payment_terms TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          approved_at INTEGER,
          guarantees TEXT,
          event_end_date TEXT
        )
      ''');
      await native.runCustom(
        'INSERT INTO quotes (id, number, status, subtotal_cents, '
        'discount_cents, freight_cents, total_cents, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        ['q-1', 'ORC-0001', 'approved', 0, 0, 0, 0, 1, 1],
      );

      if (withOperationalLotsTable) {
        await native.runCustom('''
          CREATE TABLE operational_lots (
            id TEXT NOT NULL PRIMARY KEY,
            quote_id TEXT NOT NULL REFERENCES quotes (id) ON DELETE RESTRICT,
            number TEXT NOT NULL,
            status TEXT NOT NULL,
            event_name TEXT,
            client_name TEXT,
            event_date INTEGER,
            venue_name TEXT,
            responsible_team_member_id TEXT,
            notes TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            finalized_at INTEGER,
            cancelled_at INTEGER
          )
        ''');
        // Lote histórico real: de um único dia, com `event_date` preenchida.
        await native.runCustom(
          'INSERT INTO operational_lots (id, quote_id, number, status, '
          'event_name, event_date, created_at, updated_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'lot-legacy',
            'q-1',
            'LOT-2026-0001',
            'planned',
            'Casamento Aurora',
            1793834400000,
            1,
            1,
          ],
        );
      }

      await native.runCustom('PRAGMA user_version = 34');
      await native.close();
    }

    test(
      'upgrading a genuine v34 database adds event_end_date to '
      'operational_lots and moves to v35',
      () async {
        await buildV34Database();

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        expect(db.schemaVersion, 35);
        final version = await db.customSelect('PRAGMA user_version').getSingle();
        expect(version.read<int>('user_version'), 35);

        expect(
          await columnNames(db, 'operational_lots'),
          contains('event_end_date'),
        );
        // Aditiva: a coluna existente continua onde estava.
        expect(await columnNames(db, 'operational_lots'), contains('event_date'));

        final integrity = await db
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.read<String>('integrity_check'), 'ok');
      },
    );

    test('existing lots keep their values and event_end_date stays NULL', () async {
      await buildV34Database();

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      final row = await db
          .customSelect(
            'SELECT id, event_name, event_date, event_end_date '
            'FROM operational_lots',
          )
          .getSingle();

      expect(row.read<String>('id'), 'lot-legacy');
      expect(row.read<String>('event_name'), 'Casamento Aurora');
      expect(
        row.read<int>('event_date'),
        1793834400000,
        reason: 'a data inicial do lote histórico não pode ser tocada',
      );
      expect(
        row.read<int?>('event_end_date'),
        isNull,
        reason:
            'sem backfill: um lote de um único dia mantém a data final nula, '
            'então continua exibindo uma única data',
      );
    });

    test('reopening an already-migrated database is a no-op', () async {
      await buildV34Database();

      final first = AppDatabase.forTesting(dbFile);
      await first.close();

      final second = AppDatabase.forTesting(dbFile);
      addTearDown(second.close);

      final columns = await columnNames(second, 'operational_lots');
      expect(
        columns.where((name) => name == 'event_end_date'),
        hasLength(1),
        reason: 'reabrir não pode duplicar a coluna',
      );
      final version = await second
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 35);
    });

    test(
      'a database without the operational_lots table still migrates '
      '(table-existence guard)',
      () async {
        await buildV34Database(withOperationalLotsTable: false);

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        // Sem a guarda, `addColumn` sobre tabela inexistente falharia com
        // "no such table" e abortaria o `onUpgrade`, travando TODO acesso ao
        // banco no bootstrap — exatamente a regressão exposta no CP-1.
        expect(db.schemaVersion, 35);

        final integrity = await db
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.read<String>('integrity_check'), 'ok');
      },
    );
  });
}
