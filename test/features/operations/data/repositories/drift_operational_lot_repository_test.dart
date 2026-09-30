import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftOperationalLotRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftOperationalLotRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'operational_lot_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftOperationalLotRepository(database);
      await seedOperationalParents(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    OperationalLot buildLot({
      String id = 'lot-1',
      String quoteId = 'quote-1',
      String number = 'LOT-2026-0001',
      OperationalLotStatus status = OperationalLotStatus.planned,
      DateTime? eventEndDate,
    }) {
      return OperationalLot(
        id: id,
        quoteId: quoteId,
        number: number,
        status: status,
        eventName: 'Casamento Ana & João',
        clientName: 'Ana Silva',
        eventDate: DateTime(2026, 3, 14),
        eventEndDate: eventEndDate,
        venueName: 'Espaço Villa',
        responsibleTeamMemberId: 'member-1',
        createdAt: stamp,
        updatedAt: stamp,
      );
    }

    test('CRUD and findByNumber', () async {
      final lot = buildLot();
      await repository.insert(lot);

      expect((await repository.findById('lot-1'))?.number, 'LOT-2026-0001');
      expect((await repository.findByNumber('LOT-2026-0001'))?.id, 'lot-1');
      expect(await repository.findByNumber('LOT-2026-9999'), isNull);

      final updated = lot.copyWith(
        status: OperationalLotStatus.preparing,
        notes: 'prioridade',
      );
      await repository.update(updated);
      expect(
        (await repository.findById('lot-1'))?.status,
        OperationalLotStatus.preparing,
      );
      expect((await repository.findById('lot-1'))?.notes, 'prioridade');
      expect(
        (await repository.findById('lot-1'))?.eventName,
        'Casamento Ana & João',
      );

      await repository.delete('lot-1');
      expect(await repository.findById('lot-1'), isNull);
    });

    test('snapshot fields round-trip through persistence', () async {
      final lot = buildLot(id: 'lot-9', number: 'LOT-2026-0009').copyWith(
        finalizedAt: stamp.add(const Duration(hours: 2)),
        cancelledAt: null,
        responsibleTeamMemberId: 'member-2',
      );
      await repository.insert(lot);

      final persisted = await repository.findById('lot-9');
      expect(persisted, isNotNull);
      expect(persisted!.eventDate, DateTime(2026, 3, 14));
      expect(persisted.venueName, 'Espaço Villa');
      expect(persisted.responsibleTeamMemberId, 'member-2');
      expect(persisted.finalizedAt, stamp.add(const Duration(hours: 2)));
      expect(persisted.cancelledAt, isNull);
    });

    test('listByQuoteId and listByStatus isolate filters', () async {
      await repository.insert(buildLot());
      await repository.insert(
        buildLot(id: 'lot-2', quoteId: 'quote-2', number: 'LOT-2026-0002'),
      );
      await repository.insert(
        buildLot(
          id: 'lot-3',
          number: 'LOT-2026-0003',
          status: OperationalLotStatus.inOperation,
        ),
      );

      expect((await repository.listByQuoteId('quote-1')), hasLength(2));
      expect((await repository.listByQuoteId('quote-2')).single.id, 'lot-2');

      final planned = await repository.listByStatus(
        OperationalLotStatus.planned,
      );
      expect(planned, hasLength(2));

      final inOperation = await repository.listByStatus(
        OperationalLotStatus.inOperation,
      );
      expect(inOperation.single.id, 'lot-3');
    });

    test('number uniqueness is enforced by the database', () async {
      await repository.insert(buildLot());

      await expectLater(
        repository.insert(buildLot(id: 'lot-dupe', number: 'LOT-2026-0001')),
        throwsA(anything),
      );
    });

    test('FK restrict blocks deleting the quote of a lot', () async {
      await repository.insert(buildLot());

      await expectLater(
        (database.delete(
          database.quotes,
        )..where((row) => row.id.equals('quote-1'))).go(),
        throwsA(anything),
      );
    });

    test('FK set null clears the responsible member when deleted', () async {
      await repository.insert(buildLot());

      await (database.delete(
        database.teamMembers,
      )..where((row) => row.id.equals('member-1'))).go();

      final persisted = await repository.findById('lot-1');
      expect(persisted?.responsibleTeamMemberId, isNull);
    });

    test(
      'pagination returns pages ordered newest first and counts total',
      () async {
        await repository.insert(buildLot(id: 'lot-a', number: 'LOT-2026-0001'));
        await repository.insert(buildLot(id: 'lot-b', number: 'LOT-2026-0002'));
        await repository.insert(buildLot(id: 'lot-c', number: 'LOT-2026-0003'));
        await repository.insert(buildLot(id: 'lot-d', number: 'LOT-2026-0004'));

        expect(await repository.countAll(), 4);

        final page1 = await repository.listPage(limit: 2, offset: 0);
        expect(page1, hasLength(2));
        expect(page1.first.id, 'lot-d');
        expect(page1.last.id, 'lot-c');

        final page2 = await repository.listPage(limit: 2, offset: 2);
        expect(page2.first.id, 'lot-b');
        expect(page2.last.id, 'lot-a');

        expect(await repository.listPage(limit: 2, offset: 10), isEmpty);
      },
    );

    test('pagination by status counts and filters', () async {
      await repository.insert(buildLot(id: 'lot-1', number: 'LOT-2026-0001'));
      await repository.insert(buildLot(id: 'lot-2', number: 'LOT-2026-0002'));
      await repository.insert(
        buildLot(
          id: 'lot-3',
          number: 'LOT-2026-0003',
          status: OperationalLotStatus.finalized,
        ),
      );

      expect(await repository.countByStatus(OperationalLotStatus.planned), 2);
      expect(await repository.countByStatus(OperationalLotStatus.finalized), 1);

      final page = await repository.listPageByStatus(
        OperationalLotStatus.planned,
        limit: 1,
        offset: 1,
      );
      expect(page.single.id, 'lot-1');
    });

    // CP-2/v35 — `event_end_date` no banco real: a coluna precisa existir, ser
    // INTEGER (UTC millis) e sobreviver ao INSERT/UPDATE, não só ao fake.
    group('event_end_date (v35)', () {
      test('column exists and is nullable INTEGER', () async {
        final rows = await database
            .customSelect('PRAGMA table_info(operational_lots)')
            .get();
        final column = rows.firstWhere(
          (row) => row.read<String>('name') == 'event_end_date',
        );

        expect(column.read<String>('type').toUpperCase(), 'INTEGER');
        expect(
          column.read<int>('notnull'),
          0,
          reason: 'nullable: todo lote histórico fica sem data final',
        );
      });

      test('round-trips a multi-day range through INSERT', () async {
        await repository.insert(
          buildLot(
            id: 'lot-multi',
            number: 'LOT-2026-0007',
            eventEndDate: DateTime(2026, 3, 16, 12),
          ),
        );

        final persisted = (await repository.findById('lot-multi'))!;
        expect(persisted.eventDate, DateTime(2026, 3, 14));
        expect(persisted.eventEndDate, DateTime(2026, 3, 16, 12));
      });

      test('stays NULL for a single-day lot', () async {
        await repository.insert(buildLot(id: 'lot-single'));

        final raw = await database
            .customSelect(
              "SELECT event_end_date FROM operational_lots "
              "WHERE id = 'lot-single'",
            )
            .getSingle();

        expect(raw.read<int?>('event_end_date'), isNull);
        expect((await repository.findById('lot-single'))!.eventEndDate, isNull);
      });

      test('round-trips through UPDATE', () async {
        final lot = buildLot(id: 'lot-upd');
        await repository.insert(lot);

        await repository.update(
          lot.copyWith(eventEndDate: DateTime(2026, 3, 18, 8)),
        );

        expect(
          (await repository.findById('lot-upd'))!.eventEndDate,
          DateTime(2026, 3, 18, 8),
        );
      });

      test('UPDATE can clear it back to NULL', () async {
        final lot = buildLot(
          id: 'lot-clear',
          eventEndDate: DateTime(2026, 3, 16),
        );
        await repository.insert(lot);

        await repository.update(lot.copyWith(clearEventEndDate: true));

        expect((await repository.findById('lot-clear'))!.eventEndDate, isNull);
      });
    });
  });
}
