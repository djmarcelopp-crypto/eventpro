import 'workflow_state.dart';
import 'workflow_step.dart';
import 'workflow_summary.dart';
import 'workflow_type.dart';

/// Coordinated multi-goal operational process (never executes ERP writes).
class OperationalWorkflow {
  const OperationalWorkflow({
    required this.id,
    required this.type,
    required this.state,
    required this.steps,
    required this.summary,
    required this.createdAt,
    this.sessionId,
    this.goalIds = const [],
    this.planIds = const [],
  });

  final String id;
  final OperationalWorkflowType type;
  final OperationalWorkflowState state;
  final List<OperationalWorkflowStep> steps;
  final OperationalWorkflowSummary summary;
  final DateTime createdAt;
  final String? sessionId;
  final List<String> goalIds;
  final List<String> planIds;

  OperationalWorkflowStep? get currentStep {
    for (final s in steps) {
      if (s.status == OperationalWorkflowStepStatus.active ||
          s.status == OperationalWorkflowStepStatus.waitingConfirmation) {
        return s;
      }
    }
    for (final s in steps) {
      if (s.status == OperationalWorkflowStepStatus.pending) return s;
    }
    return null;
  }

  OperationalWorkflowStep? get nextStep {
    final current = currentStep;
    if (current == null) {
      for (final s in steps) {
        if (s.status == OperationalWorkflowStepStatus.pending) return s;
      }
      return null;
    }
    final idx = steps.indexWhere((s) => s.id == current.id);
    for (var i = idx + 1; i < steps.length; i++) {
      if (steps[i].status != OperationalWorkflowStepStatus.completed &&
          steps[i].status != OperationalWorkflowStepStatus.cancelled) {
        return steps[i];
      }
    }
    return null;
  }

  int get completedSteps => steps
      .where((s) => s.status == OperationalWorkflowStepStatus.completed)
      .length;

  int get blockedSteps => steps
      .where((s) => s.status == OperationalWorkflowStepStatus.blocked)
      .length;

  OperationalWorkflow copyWith({
    OperationalWorkflowState? state,
    List<OperationalWorkflowStep>? steps,
    OperationalWorkflowSummary? summary,
  }) {
    return OperationalWorkflow(
      id: id,
      type: type,
      state: state ?? this.state,
      steps: steps ?? this.steps,
      summary: summary ?? this.summary,
      createdAt: createdAt,
      sessionId: sessionId,
      goalIds: goalIds,
      planIds: planIds,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.name,
    'state': state.labelPt,
    'steps': steps.map((s) => s.toDeterministicMap()).toList(),
    'summary': summary.toDeterministicMap(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'sessionId': sessionId,
    'goalIds': goalIds,
    'planIds': planIds,
    'executes': false,
    'persists': false,
  };
}
