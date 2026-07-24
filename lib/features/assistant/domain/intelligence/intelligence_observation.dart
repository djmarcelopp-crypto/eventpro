/// CP-8 — operational intelligence observation (never executes).
class IntelligenceObservation {
  const IntelligenceObservation({
    required this.timestamp,
    required this.generated,
    required this.refreshes,
    required this.criticalStates,
    required this.healthyStates,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int generated;
  final int refreshes;
  final int criticalStates;
  final int healthyStates;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'generated': generated,
    'refreshes': refreshes,
    'criticalStates': criticalStates,
    'healthyStates': healthyStates,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class IntelligenceObserver {
  void record(IntelligenceObservation observation);
}

class NoopIntelligenceObserver implements IntelligenceObserver {
  const NoopIntelligenceObserver();

  @override
  void record(IntelligenceObservation observation) {}
}

class CollectingIntelligenceObserver implements IntelligenceObserver {
  CollectingIntelligenceObserver();

  final List<IntelligenceObservation> records = [];

  @override
  void record(IntelligenceObservation observation) {
    records.add(observation);
  }
}
