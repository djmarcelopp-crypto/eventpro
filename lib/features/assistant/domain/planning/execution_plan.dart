import 'goal_type.dart';
import 'plan_status.dart';
import 'plan_step.dart';
import 'plan_summary.dart';

/// CP-4 — structured execution plan (organization only).
class ExecutionPlan {
  const ExecutionPlan({
    required this.planId,
    required this.goalType,
    required this.summary,
    required this.steps,
    required this.status,
    required this.requiresConfirmation,
    required this.estimatedActions,
    required this.createdAt,
    this.goalId,
  });

  final String planId;
  final GoalType goalType;
  final PlanSummary summary;
  final List<PlanStep> steps;
  final PlanStatus status;
  final bool requiresConfirmation;
  final int estimatedActions;
  final DateTime createdAt;
  final String? goalId;

  PlanStep? get nextStep {
    for (final step in steps) {
      if (step.status == PlanStatus.ready) return step;
      if (step.status == PlanStatus.waiting && step.blockedReason == null) {
        return step;
      }
    }
    return null;
  }

  int get blockedSteps =>
      steps.where((s) => s.status == PlanStatus.blocked).length;

  ExecutionPlan copyWith({
    PlanStatus? status,
    List<PlanStep>? steps,
    PlanSummary? summary,
    bool? requiresConfirmation,
    int? estimatedActions,
  }) {
    return ExecutionPlan(
      planId: planId,
      goalType: goalType,
      summary: summary ?? this.summary,
      steps: steps ?? this.steps,
      status: status ?? this.status,
      requiresConfirmation: requiresConfirmation ?? this.requiresConfirmation,
      estimatedActions: estimatedActions ?? this.estimatedActions,
      createdAt: createdAt,
      goalId: goalId,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'planId': planId,
    'goalType': goalType.name,
    'summary': summary.toDeterministicMap(),
    'steps': steps.map((s) => s.toDeterministicMap()).toList(),
    'status': status.labelPt,
    'requiresConfirmation': requiresConfirmation,
    'estimatedActions': estimatedActions,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'goalId': goalId,
    'executes': false,
    'persists': false,
  };
}
