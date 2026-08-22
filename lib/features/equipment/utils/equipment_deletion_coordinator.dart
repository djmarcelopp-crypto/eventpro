import '../data/services/equipment_image_storage_service.dart';
import '../models/equipment.dart';
import '../models/equipment_delete_result.dart';
import '../providers/equipment_provider.dart';

/// Coordinates permanent equipment deletion with physical photo cleanup.
///
/// Mirrors the Catalog deletion coordinator: the domain row is deleted first;
/// the committed photo (if any) is removed from local storage afterwards.
/// A storage failure never fails the deletion — it surfaces as a cleanup
/// warning so the PO can still remove the item.
abstract class EquipmentDeletionCoordinator {
  static Future<EquipmentDeleteResult> deletePermanently({
    required String equipmentId,
    required EquipmentNotifier notifier,
    required EquipmentImageStorageService imageStorage,
  }) async {
    final equipment = notifier.findById(equipmentId);
    if (equipment == null) {
      return const EquipmentDeleteResult(
        status: EquipmentDeleteStatus.notFound,
      );
    }

    final imageReference = equipment.imageReference;

    try {
      final deleteResult = await notifier.deleteEquipment(equipmentId);

      if (deleteResult.status == EquipmentDeleteStatus.notFound) {
        return deleteResult;
      }

      if (imageReference == null) {
        return deleteResult;
      }

      try {
        await imageStorage.deleteCommitted(imageReference);
        return deleteResult;
      } catch (_) {
        return const EquipmentDeleteResult(
          status: EquipmentDeleteStatus.deletedWithImageCleanupWarning,
        );
      }
    } catch (_) {
      return const EquipmentDeleteResult(status: EquipmentDeleteStatus.failure);
    }
  }

  /// Convenience for tests / non-DAO flows: reads the item directly.
  static Future<EquipmentDeleteResult> deletePermanentlyWith(
    Equipment equipment, {
    required Future<void> Function(String id) deleteRow,
    required EquipmentImageStorageService imageStorage,
  }) async {
    final imageReference = equipment.imageReference;

    try {
      await deleteRow(equipment.id);
    } catch (_) {
      return const EquipmentDeleteResult(status: EquipmentDeleteStatus.failure);
    }

    if (imageReference == null) {
      return const EquipmentDeleteResult(status: EquipmentDeleteStatus.deleted);
    }

    try {
      await imageStorage.deleteCommitted(imageReference);
      return const EquipmentDeleteResult(status: EquipmentDeleteStatus.deleted);
    } catch (_) {
      return const EquipmentDeleteResult(
        status: EquipmentDeleteStatus.deletedWithImageCleanupWarning,
      );
    }
  }
}
