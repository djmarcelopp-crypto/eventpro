// v33 -> v34: DATA FINAL DO EVENTO + GARANTIAS.
//
// Migração puramente ADITIVA e sem backfill:
// 1. `quote_event_snapshots.event_end_date` (nullable) — faixa multi-dia;
// 2. `quotes.guarantees` (nullable) — texto livre por orçamento;
// 3. `contract_event_snapshots.event_end_date` (nullable) — faixa congelada.
//
// Por que NÃO há backfill (diferença deliberada em relação à v33): a v33
// precisou POVOAR uma tabela NOVA (`contract_event_snapshots`) com dados que já
// existiam no orçamento. Aqui as tabelas já existem e já estão populadas, e a
// origem da cópia (`quote_event_snapshots.event_end_date`) nasce NULL nesta
// mesma migração — um backfill copiaria NULL -> NULL. Além disso, preencher a
// fotografia congelada de um contrato antigo com um segundo dia inventaria um
// dado que não existia no instante do congelamento, violando a imutabilidade
// do snapshot. Nenhum UPDATE, DELETE ou reordenação é executado.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre/cria o banco cru na v33 (não roda as migrações reais).
class _RawV33User implements QueryExecutorUser {
  @override
  int get schemaVersion => 33;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v33 -> v34 (data final + garantias)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_quote_end_date_and_guarantees_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    /// Nomes das colunas de [table] via PRAGMA — permite provar tanto a
    /// presença quanto a AUSÊNCIA DE DUPLICAÇÃO após reabertura.
    Future<List<String>> columnNames(AppDatabase db, String table) async {
      final rows = await db.customSelect('PRAGMA table_info($table)').get();
      return rows.map((row) => row.read<String>('name')).toList();
    }

    /// Cria um banco v33 representativo: SEM `event_end_date` nas duas
    /// fotografias e SEM `guarantees` em `quotes`. A tabela
    /// `contract_event_snapshots` JÁ existe e JÁ está populada (foi criada na
    /// v33) — é exatamente isso que o diferencia da migração anterior.
    Future<void> buildV33Database({
      bool withContractSnapshotsTable = true,
      bool withQuotesTable = true,
      bool withQuoteEventSnapshotsTable = true,
    }) async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV33User());

      if (withQuotesTable) {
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
            approved_at INTEGER
          )
        ''');
      }

      if (withQuoteEventSnapshotsTable) {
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
            guest_count INTEGER,
            honoree_name TEXT
          )
        ''');
      }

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

      if (withContractSnapshotsTable) {
        await native.runCustom('''
          CREATE TABLE contract_event_snapshots (
            contract_id TEXT NOT NULL PRIMARY KEY,
            name TEXT,
            type TEXT,
            event_date TEXT,
            start_time TEXT,
            end_time TEXT,
            venue_name TEXT,
            address_summary TEXT,
            guest_count INTEGER,
            honoree_name TEXT,
            frozen_at INTEGER NOT NULL
          )
        ''');
      }

      // ORÇAMENTO MULTI-DIA — o caso que motivou a v34. Na v33 o segundo dia
      // simplesmente não existe no schema: só a data inicial é persistível.
      if (withQuotesTable) {
        await native.runCustom(
          'INSERT INTO quotes (id, number, status, subtotal_cents, '
          'discount_cents, freight_cents, total_cents, notes, revision, '
          'created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'quote-multi',
            'ORC-1',
            'approved',
            150000,
            0,
            0,
            150000,
            'Observações do cliente',
            1,
            1690000000000,
            1690000000000,
          ],
        );

        // ORÇAMENTO DE UM DIA — guarda de regressão do comportamento atual.
        await native.runCustom(
          'INSERT INTO quotes (id, number, status, subtotal_cents, '
          'discount_cents, freight_cents, total_cents, notes, revision, '
          'created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'quote-single',
            'ORC-2',
            'draft',
            90000,
            0,
            0,
            90000,
            '',
            1,
            1695000000000,
            1695000000000,
          ],
        );

        // ORÇAMENTO SEM SNAPSHOT DE EVENTO — caso de borda já documentado.
        await native.runCustom(
          'INSERT INTO quotes (id, number, status, subtotal_cents, '
          'discount_cents, freight_cents, total_cents, notes, revision, '
          'created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'quote-orphan',
            'ORC-3',
            'draft',
            1000,
            0,
            0,
            1000,
            '',
            1,
            1699000000000,
            1699000000000,
          ],
        );
      }

      if (withQuoteEventSnapshotsTable) {
        await native.runCustom(
          'INSERT INTO quote_event_snapshots (quote_id, name, type, '
          'event_date, start_time, end_time, venue_name, address_summary, '
          'guest_count, honoree_name) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'quote-multi',
            'Casamento',
            'Casamento',
            '2026-11-07',
            '18:00',
            '02:00',
            'Espaço Aurora',
            'Av. Central, 100',
            180,
            'Maria',
          ],
        );
        await native.runCustom(
          'INSERT INTO quote_event_snapshots (quote_id, name, event_date) '
          'VALUES (?, ?, ?)',
          ['quote-single', 'Corporativo', '2026-09-20'],
        );
      }

      await native.runCustom(
        'INSERT INTO contracts (id, quote_id, contract_number, status, '
        'generated_at, created_at, updated_at, notes) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'ctr-multi',
          'quote-multi',
          'CTR-2026-0001',
          'generated',
          1700000000000,
          1690000000000,
          1700000000000,
          '',
        ],
      );
      await native.runCustom(
        'INSERT INTO contracts (id, quote_id, contract_number, status, '
        'created_at, updated_at, notes) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          'ctr-orphan',
          'quote-orphan',
          'CTR-2026-0002',
          'draft',
          1699000000000,
          1699000000000,
          '',
        ],
      );

      if (withContractSnapshotsTable) {
        // Fotografia JÁ congelada na v33: dado histórico real, de um único dia.
        await native.runCustom(
          'INSERT INTO contract_event_snapshots (contract_id, name, type, '
          'event_date, start_time, end_time, venue_name, address_summary, '
          'guest_count, honoree_name, frozen_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'ctr-multi',
            'Casamento',
            'Casamento',
            '2026-11-07',
            '18:00',
            '02:00',
            'Espaço Aurora',
            'Av. Central, 100',
            180,
            'Maria',
            1700000000000,
          ],
        );
      }

      await native.runCustom('PRAGMA user_version = 33');
      await native.close();
    }

    test(
      'upgrading a genuine v33 database adds event_end_date to both event '
      'snapshots and guarantees to quotes, and moves to v34',
      () async {
        await buildV33Database();

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        expect(db.schemaVersion, 34);
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 34);

        expect(await columnNames(db, 'quotes'), contains('guarantees'));
        expect(
          await columnNames(db, 'quote_event_snapshots'),
          contains('event_end_date'),
        );
        expect(
          await columnNames(db, 'contract_event_snapshots'),
          contains('event_end_date'),
        );

        final integrity = await db
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.read<String>('integrity_check'), 'ok');
      },
    );

    test('existing rows keep their values and the new columns stay NULL', () async {
      await buildV33Database();

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      final quotes = await db.select(db.quotes).get();
      expect(quotes, hasLength(3));

      final multi = quotes.firstWhere((row) => row.id == 'quote-multi');
      expect(multi.number, 'ORC-1');
      expect(multi.status, 'approved');
      expect(multi.totalCents, 150000);
      expect(multi.notes, 'Observações do cliente');
      expect(
        multi.guarantees,
        isNull,
        reason: 'a coluna nasce NULL — nenhum conteúdo é inventado',
      );

      final snapshot =
          await (db.select(db.quoteEventSnapshots)
                ..where((row) => row.quoteId.equals('quote-multi')))
              .getSingle();
      expect(snapshot.name, 'Casamento');
      expect(snapshot.eventDate, '2026-11-07');
      expect(snapshot.honoreeName, 'Maria');
      expect(
        snapshot.eventEndDate,
        isNull,
        reason: 'orçamentos históricos seguem sendo de um único dia',
      );
    });

    test(
      'a snapshot frozen in v33 is never rewritten: no backfill, no '
      'overwrite, no duplicated row',
      () async {
        await buildV33Database();

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        final rows = await db.select(db.contractEventSnapshots).get();
        expect(rows, hasLength(1), reason: 'v34 não cria nem remove linhas');

        final frozen = rows.single;
        expect(frozen.contractId, 'ctr-multi');
        expect(frozen.name, 'Casamento');
        expect(frozen.eventDate, '2026-11-07');
        expect(frozen.venueName, 'Espaço Aurora');
        expect(frozen.guestCount, 180);
        expect(frozen.honoreeName, 'Maria');
        expect(frozen.frozenAt, 1700000000000);
        expect(
          frozen.eventEndDate,
          isNull,
          reason:
              'a fotografia congelada não ganha dado retroativo: o segundo dia '
              'não era conhecido no instante do congelamento',
        );

        // Contrato órfão de evento continua sem fotografia.
        expect(rows.where((row) => row.contractId == 'ctr-orphan'), isEmpty);
      },
    );

    test(
      're-opening the database is a no-op: the column is never added twice '
      'and a curated value is preserved',
      () async {
        await buildV33Database();

        final first = AppDatabase.forTesting(dbFile);
        await first.customStatement(
          "UPDATE contract_event_snapshots "
          "SET event_end_date = '2026-11-08' WHERE contract_id = 'ctr-multi'",
        );
        await first.close();

        final second = AppDatabase.forTesting(dbFile);
        addTearDown(second.close);

        final columns = await columnNames(second, 'contract_event_snapshots');
        expect(
          columns.where((name) => name == 'event_end_date'),
          hasLength(1),
          reason:
              'ensureColumn é guardado por PRAGMA table_info — um addColumn '
              'cego falharia com duplicate column name',
        );

        final rows = await second.select(second.contractEventSnapshots).get();
        expect(rows, hasLength(1));
        expect(
          rows.single.eventEndDate,
          '2026-11-08',
          reason: 'a migração nunca sobrescreve a fotografia',
        );
      },
    );

    test('the new columns accept writes after the migration', () async {
      await buildV33Database();

      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);

      await db.customStatement(
        "UPDATE quote_event_snapshots SET event_end_date = '2026-11-08' "
        "WHERE quote_id = 'quote-multi'",
      );
      await db.customStatement(
        "UPDATE quotes SET guarantees = 'Equipe técnica dedicada.' "
        "WHERE id = 'quote-multi'",
      );
      await db.customStatement(
        "UPDATE contract_event_snapshots SET event_end_date = '2026-11-08' "
        "WHERE contract_id = 'ctr-multi'",
      );

      final snapshot =
          await (db.select(db.quoteEventSnapshots)
                ..where((row) => row.quoteId.equals('quote-multi')))
              .getSingle();
      expect(snapshot.eventEndDate, '2026-11-08');

      final multi = (await db.select(db.quotes).get()).firstWhere(
        (row) => row.id == 'quote-multi',
      );
      expect(multi.guarantees, 'Equipe técnica dedicada.');

      final frozen = (await db.select(db.contractEventSnapshots).get()).single;
      expect(frozen.eventEndDate, '2026-11-08');
    });

    test(
      'a v33 database without contract_event_snapshots upgrades without '
      'failing (defensive table guard)',
      () async {
        await buildV33Database(withContractSnapshotsTable: false);

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        expect(db.schemaVersion, 34);
        expect(await columnNames(db, 'quotes'), contains('guarantees'));
        expect(
          await columnNames(db, 'quote_event_snapshots'),
          contains('event_end_date'),
        );
        // A tabela ausente continua ausente — a migração não a inventa.
        expect(await columnNames(db, 'contract_event_snapshots'), isEmpty);
      },
    );

    test(
      'a v33 database without quotes upgrades without failing (defensive '
      'table guard)',
      () async {
        // Cenário real: fixtures e bancos parciais de domínio que não têm o
        // conjunto completo de tabelas. Sem a guarda, o `addColumn` em
        // `quotes` aborta o `onUpgrade` e trava TODO acesso ao banco.
        await buildV33Database(
          withQuotesTable: false,
          withQuoteEventSnapshotsTable: false,
        );

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        expect(db.schemaVersion, 34);
        expect(await columnNames(db, 'quotes'), isEmpty);
        expect(
          await columnNames(db, 'quote_event_snapshots'),
          isEmpty,
        );
        // A tabela que existe foi migrada normalmente.
        expect(
          await columnNames(db, 'contract_event_snapshots'),
          contains('event_end_date'),
        );
      },
    );

    test(
      'a v33 database without any of the three tables upgrades cleanly',
      () async {
        await buildV33Database(
          withQuotesTable: false,
          withQuoteEventSnapshotsTable: false,
          withContractSnapshotsTable: false,
        );

        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);

        expect(db.schemaVersion, 34);
        final integrity = await db
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.read<String>('integrity_check'), 'ok');
      },
    );
  });
}
