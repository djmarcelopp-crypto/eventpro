import 'lot_status_history_entry.dart';

/// Outcome of `LotStatusHistoryService.record`.
enum LotStatusHistoryOperationStatus { success, failure }

/// Result of recording a lot status change into the history/audit trail.
class LotStatusHistoryOperationResult {
  const LotStatusHistoryOperationResult._({required this.status, this.entry});

  factory LotStatusHistoryOperationResult.success(LotStatusHistoryEntry entry) {
    return LotStatusHistoryOperationResult._(
      status: LotStatusHistoryOperationStatus.success,
      entry: entry,
    );
  }

  factory LotStatusHistoryOperationResult.failure() {
    return const LotStatusHistoryOperationResult._(
      status: LotStatusHistoryOperationStatus.failure,
    );
  }

  final LotStatusHistoryOperationStatus status;
  final LotStatusHistoryEntry? entry;

  bool get isSuccess => status == LotStatusHistoryOperationStatus.success;
}
