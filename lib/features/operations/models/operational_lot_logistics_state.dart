import 'lot_checkpoint.dart';
import 'lot_checkpoint_status.dart';
import 'lot_checkpoint_type.dart';
import '../utils/lot_checkpoint_transitions.dart';

/// Derived logistics situation of an [OperationalLot] (FASE 3F).
///
/// Computed from the registered [LotCheckpoint]s — never persisted. The
/// persistent lot status (FASE 3E homologated UI) is untouched.
class OperationalLotLogisticsState {
  const OperationalLotLogisticsState({
    required this.currentStep,
    required this.nextStep,
    required this.completedSteps,
    required this.isComplete,
    required this.latestCheckpointAt,
  });

  /// Last completed cycle step, or `null` when the cycle has not started.
  final LotCheckpointType? currentStep;

  /// Next allowed step, or `null` when the cycle is complete.
  final LotCheckpointType? nextStep;

  /// Ordered set of cycle steps already completed.
  final List<LotCheckpointType> completedSteps;

  final bool isComplete;

  /// Occurred-at of the latest checkpoint, or `null` when none registered.
  final DateTime? latestCheckpointAt;

  /// Derives the logistics situation from the registered checkpoints.
  ///
  /// Only `completed` checkpoints advance the cycle; a `pending` checkpoint
  /// records the current step but does not unlock the next one.
  static OperationalLotLogisticsState fromCheckpoints(
    List<LotCheckpoint> checkpoints,
  ) {
    final sorted = [...checkpoints]
      ..sort((a, b) {
        final byOccurredAt = a.occurredAt.compareTo(b.occurredAt);
        if (byOccurredAt != 0) {
          return byOccurredAt;
        }
        return a.createdAt.compareTo(b.createdAt);
      });

    final completed = <LotCheckpointType>[];
    LotCheckpointType? currentStep;
    for (final checkpoint in sorted) {
      if (checkpoint.status != LotCheckpointStatus.completed) {
        continue;
      }
      if (!completed.contains(checkpoint.type)) {
        completed.add(checkpoint.type);
      }
      currentStep = checkpoint.type;
    }

    return OperationalLotLogisticsState(
      currentStep: currentStep,
      nextStep: LotCheckpointTransitions.next(currentStep),
      completedSteps: List.unmodifiable(completed),
      isComplete: LotCheckpointTransitions.isComplete(currentStep),
      latestCheckpointAt: sorted.isEmpty ? null : sorted.last.occurredAt,
    );
  }

  bool isStepCompleted(LotCheckpointType type) => completedSteps.contains(type);
}
