import 'package:eventpro/features/operations/models/lot_equipment_item.dart';

/// Domain contract for persisting [LotEquipmentItem] link rows.
abstract class LotEquipmentItemRepository {
  /// Items for a given lot, ordered by [LotEquipmentItem.createdAt].
  Future<List<LotEquipmentItem>> listByLotId(String lotId);

  Future<LotEquipmentItem?> findById(String id);

  Future<void> insert(LotEquipmentItem item);

  Future<void> update(LotEquipmentItem item);

  Future<void> delete(String id);
}
