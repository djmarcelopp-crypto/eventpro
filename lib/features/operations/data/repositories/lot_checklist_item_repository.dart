import 'package:eventpro/features/operations/models/lot_checklist_item.dart';

/// Domain contract for persisting [LotChecklistItem] rows.
abstract class LotChecklistItemRepository {
  /// Items for a given lot, ordered by [LotChecklistItem.sortOrder].
  Future<List<LotChecklistItem>> listByLotId(String lotId);

  Future<LotChecklistItem?> findById(String id);

  Future<void> insert(LotChecklistItem item);

  Future<void> update(LotChecklistItem item);

  Future<void> delete(String id);
}
