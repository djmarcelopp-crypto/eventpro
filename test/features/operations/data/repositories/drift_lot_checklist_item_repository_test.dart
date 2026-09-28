import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotChecklistItemRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotChecklistItemRepository repository;

    final stamp = DateTime(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_checklist_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotChecklistItemRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CRUD and listByLotId ordered by sortOrder', () async {
      final a = LotChecklistItem(
        id: 'lci-a',
        lotId: 'lot-1',
        title: 'Equipamentos conferidos',
        category: LotChecklistCategory.equipment,
        sortOrder: 2,
        createdAt: stamp,
      );
      final b = LotChecklistItem(
        id: 'lci-b',
        lotId: 'lot-1',
        title: 'Documentação',
        category: LotChecklistCategory.documentation,
        sortOrder: 1,
        createdAt: stamp,
      );

      await repository.insert(a);
      await repository.insert(b);

      final items = await repository.listByLotId('lot-1');
      expect(items.first.id, 'lci-b');
      expect(items.last.id, 'lci-a');

      final done = a.markDone(stamp.add(const Duration(hours: 1)));
      await repository.update(done);
      final persisted = await repository.findById('lci-a');
      expect(persisted?.isDone, isTrue);
      expect(persisted?.completedAt, stamp.add(const Duration(hours: 1)));
      expect(persisted?.category, LotChecklistCategory.equipment);

      await repository.delete('lci-b');
      expect(await repository.findById('lci-b'), isNull);
    });

    test(
      'FK cascade deletes checklist items when the lot is deleted',
      () async {
        await repository.insert(
          LotChecklistItem(
            id: 'lci-1',
            lotId: 'lot-1',
            title: 'Conferência final',
            category: LotChecklistCategory.finalCheck,
            sortOrder: 1,
            createdAt: stamp,
          ),
        );

        await (database.delete(
          database.operationalLots,
        )..where((row) => row.id.equals('lot-1'))).go();

        expect(await repository.listByLotId('lot-1'), isEmpty);
      },
    );

    test('FK rejects insert with unknown lot', () async {
      await expectLater(
        repository.insert(
          LotChecklistItem(
            id: 'bad-lot',
            lotId: 'missing',
            title: 'X',
            category: LotChecklistCategory.finalCheck,
            sortOrder: 1,
            createdAt: stamp,
          ),
        ),
        throwsA(anything),
      );
    });
  });
}
