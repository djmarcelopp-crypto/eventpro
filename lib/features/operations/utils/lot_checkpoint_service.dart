import 'package:eventpro/features/operations/data/repositories/lot_checkpoint_repository.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_operation_result.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_status.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';
import 'package:eventpro/features/operations/models/operational_lot_logistics_state.dart';
import 'package:eventpro/features/operations/utils/lot_checkpoint_transitions.dart';
import 'package:eventpro/features/operations/utils/lot_checkpoint_validator.dart';
import 'package:uuid/uuid.dart';

/// Registers operational checkpoints of the logistics cycle (FASE 3F) on an
/// [OperationalLot].
///
/// Each checkpoint is a logistics step event
/// (separation → conference → loading → inTransit → delivery → checkpoint →
/// return → devolution → finalization). [LotCheckpointTransitions] is the
/// single ordering matrix; services never redefine it.
///
/// The persistent lot status (FASE 3E homologated UI) is untouched — the
/// logistics situation is derived from the registered checkpoints.
///
/// Finalized/cancelled lots reject new checkpoints. No automatic status
/// transition is triggered by a checkpoint.
class LotCheckpointService {
  LotCheckpointService({
    required LotCheckpointRepository checkpointRepository,
    required OperationalLotRepository lotRepository,
    DateTime Function()? clock,
  }) : _checkpointRepository = checkpointRepository,
       _lotRepository = lotRepository,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final LotCheckpointRepository _checkpointRepository;
  final OperationalLotRepository _lotRepository;
  final DateTime Function() _clock;

  /// Registers a checkpoint of the logistics cycle.
  ///
  /// [status] defaults to [LotCheckpointStatus.completed]. A
  /// [LotCheckpointStatus.pending] checkpoint records the current step without
  /// unlocking the next one. Ordering is enforced by
  /// [LotCheckpointTransitions.canRegister] against the last completed step.
  Future<LotCheckpointOperationResult> register({
    required String lotId,
    required LotCheckpointType type,
    LotCheckpointStatus status = LotCheckpointStatus.completed,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? observation,
    int? quantityChecked,
  }) async {
    final lot = await _lotRepository.findById(lotId);
    if (lot == null) {
      return LotCheckpointOperationResult.notFound();
    }
    if (!lot.isOperable) {
      return LotCheckpointOperationResult.lotClosed();
    }

    final timestamp = occurredAt ?? _clock();
    final checkpoint = LotCheckpoint(
      id: _uuid.v7(),
      lotId: lotId,
      type: type,
      status: status,
      occurredAt: timestamp,
      responsibleTeamMemberId: responsibleTeamMemberId,
      observation: observation,
      quantityChecked: quantityChecked,
      createdAt: timestamp,
    );

    final validation = LotCheckpointValidator.validate(checkpoint);
    if (!validation.isValid) {
      return LotCheckpointOperationResult.validationFailed(validation.errors);
    }

    final existing = await _checkpointRepository.listByLotId(lotId);
    final lastCompleted = _lastCompletedType(existing);
    if (!LotCheckpointTransitions.canRegister(
      type,
      lastCompletedType: lastCompleted,
    )) {
      return LotCheckpointOperationResult.invalidTransition();
    }

    try {
      await _checkpointRepository.insert(checkpoint);
      return LotCheckpointOperationResult.success(checkpoint);
    } catch (_) {
      return LotCheckpointOperationResult.failure();
    }
  }

  Future<List<LotCheckpoint>> listByLotId(String lotId) {
    return _checkpointRepository.listByLotId(lotId);
  }

  /// Derives the current logistics situation from the registered checkpoints.
  Future<OperationalLotLogisticsState> logisticsStateOf(String lotId) async {
    final checkpoints = await _checkpointRepository.listByLotId(lotId);
    return OperationalLotLogisticsState.fromCheckpoints(checkpoints);
  }

  /// Last completed step among [checkpoints], or `null` when none.
  static LotCheckpointType? _lastCompletedType(
    List<LotCheckpoint> checkpoints,
  ) {
    LotCheckpointType? last;
    for (final checkpoint in checkpoints) {
      if (checkpoint.status != LotCheckpointStatus.completed) {
        continue;
      }
      last = checkpoint.type;
    }
    return last;
  }
}
