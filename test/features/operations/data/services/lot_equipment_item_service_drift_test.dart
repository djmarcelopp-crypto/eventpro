import 'dart:io';

import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/drift_operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item_operation_result.dart';
import 'package:eventpro/features/operations/utils/lot_equipment_item_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';
import '../../operations_test_helpers.dart';

void main() {
  group('LotEquipmentItemService (persistência real Drift)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotEquipmentItemRepository itemRepository;
    late DriftOperationalLotRepository lotRepository;
    late LotEquipmentItemService service;

    final fixedNow = DateTime(2026, 8, 1, 12);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_equipment_item_service_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
      itemRepository = DriftLotEquipmentItemRepository(database);
      lotRepository = DriftOperationalLotRepository(database);
      service = LotEquipmentItemService(
        itemRepository: itemRepository,
        lotRepository: lotRepository,
        clock: () => fixedNow,
      );
      await itemRepository.insert(buildLotEquipmentItem());
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('full cycle separação → conferência → saída → retorno', () async {
      final separation = await service.recordSeparation(
        itemId: 'lei-1',
        quantity: 10,
      );
      expect(separation.status, LotEquipmentItemOperationStatus.success);

      final check = await service.recordCheck(itemId: 'lei-1', quantity: 10);
      expect(check.status, LotEquipmentItemOperationStatus.success);

      final departure = await service.recordDeparture(
        itemId: 'lei-1',
        quantity: 8,
      );
      expect(departure.status, LotEquipmentItemOperationStatus.success);

      final returned = await service.recordReturn(
        itemId: 'lei-1',
        quantity: 8,
      );
      expect(returned.status, LotEquipmentItemOperationStatus.success);

      final persisted = await itemRepository.findById('lei-1');
      expect(persisted!.separatedQuantity, 10);
      expect(persisted.checkedQuantity, 10);
      expect(persisted.departureQuantity, 8);
      expect(persisted.returnQuantity, 8);
      expect(persisted.updatedAt, fixedNow);
      expect(persisted.plannedQuantity, 10);
    });

    test('rejected quantities are not persisted', () async {
      final result = await service.recordDeparture(
        itemId: 'lei-1',
        quantity: 11,
      );

      expect(result.status, LotEquipmentItemOperationStatus.validationFailed);

      final persisted = await itemRepository.findById('lei-1');
      expect(persisted!.departureQuantity, 0);
    });

    test('blocks changes when the lot is finalized in the database', () async {
      await database
          .update(database.operationalLots)
          .write(const OperationalLotsCompanion(status: Value('finalized')));

      final result = await service.recordSeparation(
        itemId: 'lei-1',
        quantity: 5,
      );

      expect(result.status, LotEquipmentItemOperationStatus.lotClosed);
    });
  });
}
