/// CP-9 — planning observation (no execution / no persistence).
class PlanningObservation {
  const PlanningObservation({
    required this.timestamp,
    required this.goalType,
    required this.stepsGenerated,
    required this.blockedSteps,
    required this.requiresConfirmation,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final String goalType;
  final int stepsGenerated;
  final int blockedSteps;
  final bool requiresConfirmation;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'goalType': goalType,
    'stepsGenerated': stepsGenerated,
    'blockedSteps': blockedSteps,
    'requiresConfirmation': requiresConfirmation,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class PlanningObserver {
  void record(PlanningObservation observation);
}

class NoopPlanningObserver implements PlanningObserver {
  const NoopPlanningObserver();

  @override
  void record(PlanningObservation observation) {}
}

class CollectingPlanningObserver implements PlanningObserver {
  CollectingPlanningObserver();

  final List<PlanningObservation> records = [];

  @override
  void record(PlanningObservation observation) {
    records.add(observation);
  }
}
