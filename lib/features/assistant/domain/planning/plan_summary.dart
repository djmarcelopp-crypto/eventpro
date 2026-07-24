import 'goal_type.dart';
import 'plan_status.dart';

/// Compact human-readable plan summary.
class PlanSummary {
  const PlanSummary({
    required this.headline,
    required this.goalLabel,
    required this.stepCount,
    required this.statusLabel,
    this.requiresConfirmation = true,
    this.blockedCount = 0,
  });

  final String headline;
  final String goalLabel;
  final int stepCount;
  final String statusLabel;
  final bool requiresConfirmation;
  final int blockedCount;

  factory PlanSummary.fromPlan({
    required GoalType goalType,
    required PlanStatus status,
    required int stepCount,
    required int blockedCount,
    required bool requiresConfirmation,
  }) {
    return PlanSummary(
      headline: 'Plano: ${goalType.labelPt}',
      goalLabel: goalType.labelPt,
      stepCount: stepCount,
      statusLabel: status.labelPt,
      requiresConfirmation: requiresConfirmation,
      blockedCount: blockedCount,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'headline': headline,
    'goal': goalLabel,
    'stepCount': stepCount,
    'status': statusLabel,
    'requiresConfirmation': requiresConfirmation,
    'blockedCount': blockedCount,
    'executes': false,
  };
}
