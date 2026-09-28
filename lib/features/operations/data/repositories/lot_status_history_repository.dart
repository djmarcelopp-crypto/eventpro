import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';

/// Domain contract for persisting [LotStatusHistoryEntry] rows.
abstract class LotStatusHistoryRepository {
  /// Status changes for a given lot, ordered by [LotStatusHistoryEntry.changedAt].
  Future<List<LotStatusHistoryEntry>> listByLotId(String lotId);

  Future<LotStatusHistoryEntry?> findById(String id);

  Future<void> insert(LotStatusHistoryEntry entry);
}
