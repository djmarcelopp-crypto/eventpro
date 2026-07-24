/// FEATURE-005 — lifecycle counters (never logs message content).
class LifecycleObservation {
  const LifecycleObservation({
    required this.timestamp,
    required this.lifecycleOpened,
    required this.timelineViewed,
    required this.healthViewed,
    required this.blockersViewed,
    required this.nextActionViewed,
    required this.summaryGenerated,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int lifecycleOpened;
  final int timelineViewed;
  final int healthViewed;
  final int blockersViewed;
  final int nextActionViewed;
  final int summaryGenerated;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'lifecycleOpened': lifecycleOpened,
    'timelineViewed': timelineViewed,
    'healthViewed': healthViewed,
    'blockersViewed': blockersViewed,
    'nextActionViewed': nextActionViewed,
    'summaryGenerated': summaryGenerated,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class LifecycleObserver {
  void record(LifecycleObservation observation);
}

class NoopLifecycleObserver implements LifecycleObserver {
  const NoopLifecycleObserver();

  @override
  void record(LifecycleObservation observation) {}
}

class CollectingLifecycleObserver implements LifecycleObserver {
  CollectingLifecycleObserver();

  final List<LifecycleObservation> records = [];

  @override
  void record(LifecycleObservation observation) {
    records.add(observation);
  }
}
