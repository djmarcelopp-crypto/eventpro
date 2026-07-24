/// FEATURE-011 — context memory counters (never logs message content).
class ContextObservation {
  const ContextObservation({
    required this.timestamp,
    required this.contextCreated,
    required this.contextResolved,
    required this.contextExpired,
    required this.contextCleared,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int contextCreated;
  final int contextResolved;
  final int contextExpired;
  final int contextCleared;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'contextCreated': contextCreated,
    'contextResolved': contextResolved,
    'contextExpired': contextExpired,
    'contextCleared': contextCleared,
    'duration': durationMs,
    'tool': tool,
    'persists': false,
    'crossUser': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class ContextMemoryObserver {
  void record(ContextObservation observation);
}

class NoopContextMemoryObserver implements ContextMemoryObserver {
  const NoopContextMemoryObserver();

  @override
  void record(ContextObservation observation) {}
}

class CollectingContextMemoryObserver implements ContextMemoryObserver {
  CollectingContextMemoryObserver();

  final List<ContextObservation> records = [];

  @override
  void record(ContextObservation observation) {
    records.add(observation);
  }
}
