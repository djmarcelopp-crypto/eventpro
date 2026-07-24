/// CP-8 — decision explanation observation (never invents / never executes).
class DecisionObservation {
  const DecisionObservation({
    required this.timestamp,
    required this.reasonCount,
    required this.evidenceCount,
    required this.confidence,
    required this.entitiesReferenced,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int reasonCount;
  final int evidenceCount;
  final String confidence;
  final List<String> entitiesReferenced;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'reasonCount': reasonCount,
    'evidenceCount': evidenceCount,
    'confidence': confidence,
    'entitiesReferenced': entitiesReferenced,
    'duration': durationMs,
    'tool': tool,
    'invented': false,
    'executes': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class DecisionObserver {
  void record(DecisionObservation observation);
}

class NoopDecisionObserver implements DecisionObserver {
  const NoopDecisionObserver();

  @override
  void record(DecisionObservation observation) {}
}

class CollectingDecisionObserver implements DecisionObserver {
  CollectingDecisionObserver();

  final List<DecisionObservation> records = [];

  @override
  void record(DecisionObservation observation) {
    records.add(observation);
  }
}
