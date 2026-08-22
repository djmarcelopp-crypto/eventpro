import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/drift_operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_operation_result.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';
import '../../operations_test_helpers.dart';

void main() {
  group('LotChecklistService (persistência real Drift)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotChecklistItemRepository itemRepository;
    late DriftOperationalLotRepository lotRepository;
    late LotChecklistService service;

    final fixedNow = DateTime(2026, 8, 1, 12);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_checklist_service_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
      itemRepository = DriftLotChecklistItemRepository(database);
      lotRepository = DriftOperationalLotRepository(database);
      service = LotChecklistService(
        itemRepository: itemRepository,
        lotRepository: lotRepository,
        clock: () => fixedNow,
      );
      await itemRepository.insert(buildLotChecklistItem());
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('markDone persiste isDone e completedAt', () async {
      final result = await service.markDone(
        itemId: 'lci-1',
        completedAt: fixedNow,
      );

      expect(result.status, LotChecklistOperationStatus.success);

      final persisted = await itemRepository.findById('lci-1');
      expect(persisted!.isDone, isTrue);
      expect(persisted.completedAt, fixedNow);
      expect(persisted.title, isNotEmpty);
      expect(persisted.sortOrder, 1);
    });

    test('markUndone persiste a reversão e limpa completedAt', () async {
      await service.markDone(itemId: 'lci-1', completedAt: fixedNow);

      final result = await service.markUndone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.success);

      final persisted = await itemRepository.findById('lci-1');
      expect(persisted!.isDone, isFalse);
      expect(persisted.completedAt, isNull);
    });

    test('blocks changes when the lot is cancelled in the database', () async {
      await database
          .update(database.operationalLots)
          .write(const OperationalLotsCompanion(status: Value('cancelled')));

      final result = await service.markDone(itemId: 'lci-1');

      expect(result.status, LotChecklistOperationStatus.lotClosed);
    });
  });
}
