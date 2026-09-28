import 'package:eventpro/features/operations/data/repositories/lot_status_history_repository.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/lot_status_history_operation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:uuid/uuid.dart';

/// Records the history/audit trail of [OperationalLot] status changes
/// (FASE 3F).
///
/// Called automatically by `OperationalLotService.transition` after a valid
/// status change — answers "o que aconteceu com este lote e quando?".
class LotStatusHistoryService {
  LotStatusHistoryService({
    required LotStatusHistoryRepository historyRepository,
    DateTime Function()? clock,
  }) : _historyRepository = historyRepository,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final LotStatusHistoryRepository _historyRepository;
  final DateTime Function() _clock;

  /// Records a status change (`fromStatus` → `toStatus`) for [lotId].
  ///
  /// Does not re-validate the transition matrix — the caller
  /// ([OperationalLotService.transition]) has already validated it. Returns
  /// `success` with the persisted entry.
  Future<LotStatusHistoryOperationResult> record({
    required String lotId,
    required OperationalLotStatus fromStatus,
    required OperationalLotStatus toStatus,
    DateTime? changedAt,
    String? responsibleTeamMemberId,
    String? observation,
  }) async {
    final timestamp = changedAt ?? _clock();
    final entry = LotStatusHistoryEntry(
      id: _uuid.v7(),
      lotId: lotId,
      fromStatus: fromStatus,
      toStatus: toStatus,
      changedAt: timestamp,
      responsibleTeamMemberId: responsibleTeamMemberId,
      observation: observation,
      createdAt: timestamp,
    );

    try {
      await _historyRepository.insert(entry);
      return LotStatusHistoryOperationResult.success(entry);
    } catch (_) {
      return LotStatusHistoryOperationResult.failure();
    }
  }

  Future<List<LotStatusHistoryEntry>> listByLotId(String lotId) {
    return _historyRepository.listByLotId(lotId);
  }
}
