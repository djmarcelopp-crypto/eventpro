import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotEquipmentItemRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotEquipmentItemRepository repository;

    final stamp = DateTime.utc(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_equipment_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotEquipmentItemRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CRUD and listByLotId isolate lots', () async {
      final a = LotEquipmentItem(
        id: 'lei-a',
        lotId: 'lot-1',
        equipmentId: 'eq-1',
        equipmentName: 'Caixa de Som',
        plannedQuantity: 4,
        separatedQuantity: 2,
        createdAt: stamp,
        updatedAt: stamp,
      );
      final b = LotEquipmentItem(
        id: 'lei-b',
        lotId: 'lot-1',
        equipmentId: 'eq-2',
        equipmentName: 'Mesa de Som',
        plannedQuantity: 1,
        createdAt: stamp.add(const Duration(seconds: 1)),
        updatedAt: stamp,
      );

      await repository.insert(a);
      await repository.insert(b);

      final items = await repository.listByLotId('lot-1');
      expect(items, hasLength(2));
      expect(items.first.id, 'lei-a');

      final updated = a.copyWith(
        separatedQuantity: 4,
        checkedQuantity: 4,
        observation: 'tudo ok',
      );
      await repository.update(updated);
      final persisted = await repository.findById('lei-a');
      expect(persisted?.separatedQuantity, 4);
      expect(persisted?.checkedQuantity, 4);
      expect(persisted?.observation, 'tudo ok');
      expect(persisted?.plannedQuantity, 4);

      await repository.delete('lei-a');
      expect(await repository.findById('lei-a'), isNull);
    });

    test('FK cascade deletes items when the lot is deleted', () async {
      await repository.insert(
        LotEquipmentItem(
          id: 'lei-1',
          lotId: 'lot-1',
          equipmentId: 'eq-1',
          equipmentName: 'Caixa',
          plannedQuantity: 1,
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );

      await (database.delete(database.operationalLots)
            ..where((row) => row.id.equals('lot-1')))
          .go();

      expect(await repository.listByLotId('lot-1'), isEmpty);
    });

    test('FK restrict blocks deleting still-linked equipment', () async {
      await repository.insert(
        LotEquipmentItem(
          id: 'lei-1',
          lotId: 'lot-1',
          equipmentId: 'eq-1',
          equipmentName: 'Caixa',
          plannedQuantity: 1,
          createdAt: stamp,
          updatedAt: stamp,
        ),
      );

      await expectLater(
        (database.delete(database.equipments)
              ..where((row) => row.id.equals('eq-1')))
            .go(),
        throwsA(anything),
      );
    });

    test('FK rejects insert with unknown lot or equipment', () async {
      await expectLater(
        repository.insert(
          LotEquipmentItem(
            id: 'bad-lot',
            lotId: 'missing',
            equipmentId: 'eq-1',
            equipmentName: 'Caixa',
            plannedQuantity: 1,
            createdAt: stamp,
            updatedAt: stamp,
          ),
        ),
        throwsA(anything),
      );
      await expectLater(
        repository.insert(
          LotEquipmentItem(
            id: 'bad-eq',
            lotId: 'lot-1',
            equipmentId: 'missing',
            equipmentName: 'Caixa',
            plannedQuantity: 1,
            createdAt: stamp,
            updatedAt: stamp,
          ),
        ),
        throwsA(anything),
      );
    });
  });
}
