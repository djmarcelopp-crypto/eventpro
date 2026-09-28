import '../models/lot_checkpoint_type.dart';

/// Single source of truth for [LotCheckpointType] ordering (FASE 3F).
///
/// The logistics cycle is linear forward-only:
///
/// separation → conference → loading → inTransit → delivery → checkpoint →
/// return → devolution → finalization
///
/// Only [LotCheckpointType.checkpoint] may repeat (multiple operational
/// checkpoints while the material stays at the venue). [finalization] is
/// terminal. UI and services must not redefine this matrix.
abstract class LotCheckpointTransitions {
  /// Ordered list of cycle steps (first = start of the cycle).
  static const List<LotCheckpointType> cycle = [
    LotCheckpointType.separation,
    LotCheckpointType.conference,
    LotCheckpointType.loading,
    LotCheckpointType.inTransit,
    LotCheckpointType.delivery,
    LotCheckpointType.checkpoint,
    LotCheckpointType.returning,
    LotCheckpointType.devolution,
    LotCheckpointType.finalization,
  ];

  /// Step that may be registered multiple times.
  static const LotCheckpointType repeatableStep = LotCheckpointType.checkpoint;

  /// Whether [type] may be registered given the last completed checkpoint
  /// type. A `null` [lastCompletedType] means the cycle has not started.
  static bool canRegister(
    LotCheckpointType type, {
    LotCheckpointType? lastCompletedType,
  }) {
    if (type == repeatableStep && lastCompletedType == repeatableStep) {
      return true;
    }
    if (type == LotCheckpointType.finalization &&
        lastCompletedType == repeatableStep) {
      return true;
    }
    final index = cycle.indexOf(type);
    final lastIndex = lastCompletedType == null
        ? -1
        : cycle.indexOf(lastCompletedType);
    return index == lastIndex + 1;
  }

  /// The step allowed right after [lastCompletedType] (or the first step when
  /// the cycle has not started). `null` when the cycle is complete.
  static LotCheckpointType? next(LotCheckpointType? lastCompletedType) {
    if (lastCompletedType == null) {
      return cycle.first;
    }
    final index = cycle.indexOf(lastCompletedType);
    if (index == cycle.length - 1) {
      return null;
    }
    return cycle[index + 1];
  }

  /// Whether the cycle is complete (finalization was registered).
  static bool isComplete(LotCheckpointType? lastCompletedType) {
    return lastCompletedType == LotCheckpointType.finalization;
  }
}
