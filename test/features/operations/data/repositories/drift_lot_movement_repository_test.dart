import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_movement_repository.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotMovementRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotMovementRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_movement_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotMovementRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
      await database
          .into(database.lotVehicles)
          .insert(
            LotVehiclesCompanion.insert(
              id: 'lv-1',
              lotId: 'lot-1',
              vehicleId: 'veh-1',
              plate: 'ABC1D23',
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CRUD and listByLotId ordered by occurredAt', () async {
      final departure = LotMovement(
        id: 'lm-dep',
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        kind: LotMovementKind.departure,
        occurredAt: DateTime(2026, 3, 14, 8),
        responsibleTeamMemberId: 'member-1',
        notes: 'saiu completo',
        createdAt: stamp,
      );
      final returning = LotMovement(
        id: 'lm-ret',
        lotId: 'lot-1',
        lotVehicleId: 'lv-1',
        kind: LotMovementKind.returning,
        occurredAt: DateTime(2026, 3, 15, 0),
        responsibleTeamMemberId: 'member-1',
        createdAt: stamp,
      );

      await repository.insert(returning);
      await repository.insert(departure);

      final movements = await repository.listByLotId('lot-1');
      expect(movements, hasLength(2));
      expect(movements.first.kind, LotMovementKind.departure);
      expect(movements.last.kind, LotMovementKind.returning);

      final persisted = await repository.findById('lm-dep');
      expect(persisted?.lotVehicleId, 'lv-1');
      expect(persisted?.occurredAt, DateTime(2026, 3, 14, 8));
      expect(persisted?.responsibleTeamMemberId, 'member-1');
      expect(persisted?.notes, 'saiu completo');

      await repository.delete('lm-dep');
      expect(await repository.findById('lm-dep'), isNull);
    });

    test(
      'movement without vehicle is persisted (lot without vehicles)',
      () async {
        await repository.insert(
          LotMovement(
            id: 'lm-1',
            lotId: 'lot-1',
            kind: LotMovementKind.departure,
            occurredAt: DateTime(2026, 3, 14, 8),
            createdAt: stamp,
          ),
        );

        final persisted = await repository.findById('lm-1');
        expect(persisted?.lotVehicleId, isNull);
      },
    );

    test('arrival movement round-trips through Drift', () async {
      await repository.insert(
        LotMovement(
          id: 'lm-arr',
          lotId: 'lot-1',
          lotVehicleId: 'lv-1',
          kind: LotMovementKind.arrival,
          occurredAt: DateTime(2026, 3, 14, 9),
          responsibleTeamMemberId: 'member-1',
          notes: 'chegada no local',
          createdAt: stamp,
        ),
      );

      final persisted = await repository.findById('lm-arr');
      expect(persisted?.kind, LotMovementKind.arrival);
      expect(persisted?.lotVehicleId, 'lv-1');
      expect(persisted?.responsibleTeamMemberId, 'member-1');
      expect(persisted?.notes, 'chegada no local');
    });

    test(
      'FK set null clears lotVehicleId when the vehicle line is deleted',
      () async {
        await repository.insert(
          LotMovement(
            id: 'lm-1',
            lotId: 'lot-1',
            lotVehicleId: 'lv-1',
            kind: LotMovementKind.departure,
            occurredAt: DateTime(2026, 3, 14, 8),
            createdAt: stamp,
          ),
        );

        await (database.delete(
          database.lotVehicles,
        )..where((row) => row.id.equals('lv-1'))).go();

        final persisted = await repository.findById('lm-1');
        expect(persisted?.lotVehicleId, isNull);
        expect(persisted?.kind, LotMovementKind.departure);
      },
    );

    test('FK set null clears the responsible member when deleted', () async {
      await repository.insert(
        LotMovement(
          id: 'lm-1',
          lotId: 'lot-1',
          kind: LotMovementKind.departure,
          occurredAt: DateTime(2026, 3, 14, 8),
          responsibleTeamMemberId: 'member-1',
          createdAt: stamp,
        ),
      );

      await (database.delete(
        database.teamMembers,
      )..where((row) => row.id.equals('member-1'))).go();

      final persisted = await repository.findById('lm-1');
      expect(persisted?.responsibleTeamMemberId, isNull);
    });

    test('FK cascade deletes movements when the lot is deleted', () async {
      await repository.insert(
        LotMovement(
          id: 'lm-1',
          lotId: 'lot-1',
          kind: LotMovementKind.departure,
          occurredAt: DateTime(2026, 3, 14, 8),
          createdAt: stamp,
        ),
      );

      await (database.delete(
        database.operationalLots,
      )..where((row) => row.id.equals('lot-1'))).go();

      expect(await repository.listByLotId('lot-1'), isEmpty);
    });
  });
}
