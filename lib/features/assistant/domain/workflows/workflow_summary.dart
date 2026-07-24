import 'workflow_state.dart';
import 'workflow_type.dart';

/// CP-6 — human-readable operational workflow summary.
class OperationalWorkflowSummary {
  const OperationalWorkflowSummary({
    required this.objective,
    required this.currentStepLabel,
    required this.pendingItems,
    required this.blockers,
    required this.nextStepLabel,
    required this.stateLabel,
    this.workflowTypeLabel,
  });

  final String objective;
  final String currentStepLabel;
  final List<String> pendingItems;
  final List<String> blockers;
  final String nextStepLabel;
  final String stateLabel;
  final String? workflowTypeLabel;

  factory OperationalWorkflowSummary.build({
    required OperationalWorkflowType type,
    required OperationalWorkflowState state,
    required String currentStepLabel,
    required List<String> pendingItems,
    required List<String> blockers,
    required String nextStepLabel,
  }) {
    return OperationalWorkflowSummary(
      objective: type.labelPt,
      currentStepLabel: currentStepLabel,
      pendingItems: pendingItems,
      blockers: blockers,
      nextStepLabel: nextStepLabel,
      stateLabel: state.labelPt,
      workflowTypeLabel: type.labelPt,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'objective': objective,
    'currentStep': currentStepLabel,
    'pendingItems': pendingItems,
    'blockers': blockers,
    'nextStep': nextStepLabel,
    'state': stateLabel,
    'type': workflowTypeLabel,
    'executes': false,
  };
}
