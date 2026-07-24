import 'workflow_type.dart';

/// CP-8 — operational workflow observation (never executes / never persists).
class WorkflowObservation {
  const WorkflowObservation({
    required this.timestamp,
    required this.workflowType,
    required this.steps,
    required this.completedSteps,
    required this.blockedSteps,
    required this.pendingActions,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final OperationalWorkflowType workflowType;
  final int steps;
  final int completedSteps;
  final int blockedSteps;
  final int pendingActions;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'workflowType': workflowType.name,
    'steps': steps,
    'completedSteps': completedSteps,
    'blockedSteps': blockedSteps,
    'pendingActions': pendingActions,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class WorkflowObserver {
  void record(WorkflowObservation observation);
}

class NoopWorkflowObserver implements WorkflowObserver {
  const NoopWorkflowObserver();

  @override
  void record(WorkflowObservation observation) {}
}

class CollectingWorkflowObserver implements WorkflowObserver {
  CollectingWorkflowObserver();

  final List<WorkflowObservation> records = [];

  @override
  void record(WorkflowObservation observation) {
    records.add(observation);
  }
}
