import 'dart:typed_data';

import 'package:eventpro/features/equipment/data/services/equipment_image_storage_service.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_delete_result.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/utils/equipment_deletion_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeImageStorage implements EquipmentImageStorageService {
  final List<String> deletedReferences = [];

  bool failDelete = false;

  @override
  Future<String> stageFromPick({
    required Uint8List bytes,
    required String extension,
  }) async => 'staged/1.png';

  @override
  Future<String> commitStaged({
    required String stagedReference,
    required String ownerId,
  }) async => 'equipment/images/${ownerId}_1.png';

  @override
  Future<void> discardStaged(String? stagedReference) async {}

  @override
  Future<void> deleteCommitted(String? imageReference) async {
    if (failDelete) {
      throw Exception('delete failed');
    }
    if (imageReference != null) {
      deletedReferences.add(imageReference);
    }
  }

  @override
  Future<Uint8List?> readBytes(String imageReference) async => null;

  @override
  Future<bool> exists(String imageReference) async => true;
}

void main() {
  Equipment buildEquipment({
    String id = 'eq-1',
    String? imageReference = 'equipment/images/eq-1_1.jpg',
  }) {
    return Equipment(
      id: id,
      name: 'Caixa',
      categoryId: 'cat-1',
      totalQuantity: 2,
      status: EquipmentStatus.available,
      imageReference: imageReference,
      createdAt: DateTime(2026, 7, 1),
      updatedAt: DateTime(2026, 7, 1),
    );
  }

  group('EquipmentDeletionCoordinator', () {
    test('deletes row and removes committed photo when present', () async {
      final storage = _FakeImageStorage();
      final equipment = buildEquipment();

      final result = await EquipmentDeletionCoordinator.deletePermanentlyWith(
        equipment,
        deleteRow: (id) async {
          expect(id, equipment.id);
        },
        imageStorage: storage,
      );

      expect(result.status, EquipmentDeleteStatus.deleted);
      expect(storage.deletedReferences, ['equipment/images/eq-1_1.jpg']);
    });

    test('deletes row without touching storage when no photo', () async {
      final storage = _FakeImageStorage();
      final equipment = buildEquipment(imageReference: null);

      final result = await EquipmentDeletionCoordinator.deletePermanentlyWith(
        equipment,
        deleteRow: (id) async {},
        imageStorage: storage,
      );

      expect(result.status, EquipmentDeleteStatus.deleted);
      expect(storage.deletedReferences, isEmpty);
    });

    test('reports failure when row deletion throws', () async {
      final storage = _FakeImageStorage();
      final equipment = buildEquipment();

      final result = await EquipmentDeletionCoordinator.deletePermanentlyWith(
        equipment,
        deleteRow: (id) async => throw Exception('db error'),
        imageStorage: storage,
      );

      expect(result.status, EquipmentDeleteStatus.failure);
      expect(storage.deletedReferences, isEmpty);
    });

    test('warns when photo cleanup fails but row was deleted', () async {
      final storage = _FakeImageStorage()..failDelete = true;
      final equipment = buildEquipment();

      final result = await EquipmentDeletionCoordinator.deletePermanentlyWith(
        equipment,
        deleteRow: (id) async {},
        imageStorage: storage,
      );

      expect(
        result.status,
        EquipmentDeleteStatus.deletedWithImageCleanupWarning,
      );
      expect(result.isRemoved, isTrue);
    });
  });
}
