/// FEATURE-008 — preparation counters (never logs message content).
class PreparationObservation {
  const PreparationObservation({
    required this.timestamp,
    required this.preparationOpened,
    required this.readinessViewed,
    required this.issuesViewed,
    required this.recommendationsViewed,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int preparationOpened;
  final int readinessViewed;
  final int issuesViewed;
  final int recommendationsViewed;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'preparationOpened': preparationOpened,
    'readinessViewed': readinessViewed,
    'issuesViewed': issuesViewed,
    'recommendationsViewed': recommendationsViewed,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class PreparationObserver {
  void record(PreparationObservation observation);
}

class NoopPreparationObserver implements PreparationObserver {
  const NoopPreparationObserver();

  @override
  void record(PreparationObservation observation) {}
}

class CollectingPreparationObserver implements PreparationObserver {
  CollectingPreparationObserver();

  final List<PreparationObservation> records = [];

  @override
  void record(PreparationObservation observation) {
    records.add(observation);
  }
}
