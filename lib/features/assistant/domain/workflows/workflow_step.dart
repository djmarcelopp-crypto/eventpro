import 'workflow_state.dart';

/// CP-5 — single coordinated step linking goal/plan/draft/safe action ids.
class OperationalWorkflowStep {
  const OperationalWorkflowStep({
    required this.id,
    required this.status,
    this.goalId,
    this.planId,
    this.draftId,
    this.safeActionId,
    this.dependencies = const [],
    this.title = '',
    this.blockedReason,
  });

  final String id;
  final String? goalId;
  final String? planId;
  final String? draftId;
  final String? safeActionId;
  final OperationalWorkflowStepStatus status;
  final List<String> dependencies;
  final String title;
  final String? blockedReason;

  OperationalWorkflowStep copyWith({
    OperationalWorkflowStepStatus? status,
    String? blockedReason,
    bool clearBlockedReason = false,
  }) {
    return OperationalWorkflowStep(
      id: id,
      goalId: goalId,
      planId: planId,
      draftId: draftId,
      safeActionId: safeActionId,
      status: status ?? this.status,
      dependencies: dependencies,
      title: title,
      blockedReason: clearBlockedReason
          ? null
          : (blockedReason ?? this.blockedReason),
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'goalId': goalId,
    'planId': planId,
    'draftId': draftId,
    'safeActionId': safeActionId,
    'status': status.labelPt,
    'dependencies': dependencies,
    'title': title,
    'blockedReason': blockedReason,
    'executes': false,
  };
}
