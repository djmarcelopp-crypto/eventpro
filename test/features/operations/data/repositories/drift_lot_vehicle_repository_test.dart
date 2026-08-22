import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_vehicle_repository.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotVehicleRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotVehicleRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_vehicle_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotVehicleRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CRUD and listByLotId with planned window snapshot', () async {
      final vehicle = LotVehicle(
        id: 'lv-1',
        lotId: 'lot-1',
        vehicleId: 'veh-1',
        plate: 'ABC1D23',
        driverTeamMemberId: 'member-2',
        plannedDepartureAt: DateTime(2026, 3, 14, 8),
        plannedReturnAt: DateTime(2026, 3, 14, 23),
        notes: 'cheio',
        createdAt: stamp,
        updatedAt: stamp,
      );

      await repository.insert(vehicle);

      final persisted = await repository.findById('lv-1');
      expect(persisted, isNotNull);
      expect(persisted!.vehicleId, 'veh-1');
      expect(persisted.plate, 'ABC1D23');
      expect(persisted.driverTeamMemberId, 'member-2');
      expect(persisted.plannedDepartureAt, DateTime(2026, 3, 14, 8));
      expect(persisted.plannedReturnAt, DateTime(2026, 3, 14, 23));
      expect(persisted.notes, 'cheio');

      final updated = vehicle.copyWith(plate: 'XYZ9Z99', notes: 'vazio');
      await repository.update(updated);
      expect((await repository.findById('lv-1'))?.plate, 'XYZ9Z99');
      expect((await repository.findById('lv-1'))?.notes, 'vazio');
      expect((await repository.findById('lv-1'))?.vehicleId, 'veh-1');

      await repository.delete('lv-1');
      expect(await repository.findById('lv-1'), isNull);
    });

    test('FK cascade deletes vehicles when the lot is deleted', () async {
      await repository.insert(
        LotVehicle(
          id: 'lv-1',
          lotId: 'lot-1',
          vehicleId: 'veh-1',
          plate: 'ABC1D23',
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );

      await (database.delete(database.operationalLots)
            ..where((row) => row.id.equals('lot-1')))
          .go();

      expect(await repository.listByLotId('lot-1'), isEmpty);
    });

    test('FK restrict blocks deleting a still-linked vehicle', () async {
      await repository.insert(
        LotVehicle(
          id: 'lv-1',
          lotId: 'lot-1',
          vehicleId: 'veh-1',
          plate: 'ABC1D23',
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );

      await expectLater(
        (database.delete(database.vehicles)
              ..where((row) => row.id.equals('veh-1')))
            .go(),
        throwsA(anything),
      );
    });

    test('FK set null clears the driver when the member is deleted', () async {
      await repository.insert(
        LotVehicle(
          id: 'lv-1',
          lotId: 'lot-1',
          vehicleId: 'veh-1',
          plate: 'ABC1D23',
          driverTeamMemberId: 'member-2',
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );

      await (database.delete(database.teamMembers)
            ..where((row) => row.id.equals('member-2')))
          .go();

      final persisted = await repository.findById('lv-1');
      expect(persisted?.driverTeamMemberId, isNull);
      expect(persisted?.plate, 'ABC1D23');
    });
  });
}
