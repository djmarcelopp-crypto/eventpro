import 'package:eventpro/features/operations/data/repositories/lot_checkpoint_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_movement_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_status_history_repository.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/operational_lot_history_entry.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

/// Builds the aggregated operational history of an [OperationalLot]
/// (FASE 3F) — "o que aconteceu com este lote e quando?".
///
/// Combines status changes, movements and checkpoints into a single
/// time-ordered list of [OperationalLotHistoryEntry]. Descriptions are
/// deterministic (labels only); observations/notes are carried as structured
/// fields, never as free-text history.
class OperationalLotHistoryService {
  OperationalLotHistoryService({
    required LotStatusHistoryRepository statusHistoryRepository,
    required LotMovementRepository movementRepository,
    required LotCheckpointRepository checkpointRepository,
  }) : _statusHistoryRepository = statusHistoryRepository,
       _movementRepository = movementRepository,
       _checkpointRepository = checkpointRepository;

  final LotStatusHistoryRepository _statusHistoryRepository;
  final LotMovementRepository _movementRepository;
  final LotCheckpointRepository _checkpointRepository;

  /// Aggregated, time-ordered history of the lot.
  Future<List<OperationalLotHistoryEntry>> historyOf(String lotId) async {
    final historyEntries = await _statusHistoryRepository.listByLotId(lotId);
    final movements = await _movementRepository.listByLotId(lotId);
    final checkpoints = await _checkpointRepository.listByLotId(lotId);

    final events = <OperationalLotHistoryEntry>[
      for (final entry in historyEntries)
        OperationalLotHistoryEntry(
          kind: OperationalLotHistoryEventKind.statusChange,
          occurredAt: entry.changedAt,
          description: _statusChangeDescription(
            entry.fromStatus,
            entry.toStatus,
          ),
          responsibleTeamMemberId: entry.responsibleTeamMemberId,
          observation: entry.observation,
          sourceId: entry.id,
        ),
      for (final movement in movements)
        OperationalLotHistoryEntry(
          kind: OperationalLotHistoryEventKind.movement,
          occurredAt: movement.occurredAt,
          description: 'Movimento: ${movement.kind.label}',
          responsibleTeamMemberId: movement.responsibleTeamMemberId,
          observation: movement.notes,
          sourceId: movement.id,
        ),
      for (final checkpoint in checkpoints)
        OperationalLotHistoryEntry(
          kind: OperationalLotHistoryEventKind.checkpoint,
          occurredAt: checkpoint.occurredAt,
          description: 'Checkpoint: ${checkpoint.type.label}',
          responsibleTeamMemberId: checkpoint.responsibleTeamMemberId,
          observation: checkpoint.observation,
          sourceId: checkpoint.id,
        ),
    ];

    events.sort((a, b) {
      final byOccurredAt = a.occurredAt.compareTo(b.occurredAt);
      if (byOccurredAt != 0) {
        return byOccurredAt;
      }
      return a.description.compareTo(b.description);
    });
    return List.unmodifiable(events);
  }

  static String _statusChangeDescription(
    OperationalLotStatus from,
    OperationalLotStatus to,
  ) {
    return '${from.label} → ${to.label}';
  }
}
