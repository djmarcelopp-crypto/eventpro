/// FEATURE-009 — Event Brain counters (never logs message content).
class ExecutiveObservation {
  const ExecutiveObservation({
    required this.timestamp,
    required this.executiveOpened,
    required this.summaryViewed,
    required this.prioritiesViewed,
    required this.risksViewed,
    required this.conflictsViewed,
    required this.opportunitiesViewed,
    required this.recommendationsViewed,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int executiveOpened;
  final int summaryViewed;
  final int prioritiesViewed;
  final int risksViewed;
  final int conflictsViewed;
  final int opportunitiesViewed;
  final int recommendationsViewed;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'executiveOpened': executiveOpened,
    'summaryViewed': summaryViewed,
    'prioritiesViewed': prioritiesViewed,
    'risksViewed': risksViewed,
    'conflictsViewed': conflictsViewed,
    'opportunitiesViewed': opportunitiesViewed,
    'recommendationsViewed': recommendationsViewed,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class ExecutiveObserver {
  void record(ExecutiveObservation observation);
}

class NoopExecutiveObserver implements ExecutiveObserver {
  const NoopExecutiveObserver();

  @override
  void record(ExecutiveObservation observation) {}
}

class CollectingExecutiveObserver implements ExecutiveObserver {
  CollectingExecutiveObserver();

  final List<ExecutiveObservation> records = [];

  @override
  void record(ExecutiveObservation observation) {
    records.add(observation);
  }
}
