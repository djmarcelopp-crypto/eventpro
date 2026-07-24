/// CP-9 — operational insight observation (never executes).
class InsightObservation {
  const InsightObservation({
    required this.timestamp,
    required this.generated,
    required this.dismissed,
    required this.critical,
    required this.warning,
    required this.active,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int generated;
  final int dismissed;
  final int critical;
  final int warning;
  final int active;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'generated': generated,
    'dismissed': dismissed,
    'critical': critical,
    'warning': warning,
    'active': active,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class InsightObserver {
  void record(InsightObservation observation);
}

class NoopInsightObserver implements InsightObserver {
  const NoopInsightObserver();

  @override
  void record(InsightObservation observation) {}
}

class CollectingInsightObserver implements InsightObserver {
  CollectingInsightObserver();

  final List<InsightObservation> records = [];

  @override
  void record(InsightObservation observation) {
    records.add(observation);
  }
}
