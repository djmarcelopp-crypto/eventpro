/// CP-8 — operational memory observation (never executes / never persists).
class MemoryObservation {
  const MemoryObservation({
    required this.timestamp,
    required this.registered,
    required this.expired,
    required this.removed,
    required this.active,
    required this.critical,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int registered;
  final int expired;
  final int removed;
  final int active;
  final int critical;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'registered': registered,
    'expired': expired,
    'removed': removed,
    'active': active,
    'critical': critical,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class MemoryObserver {
  void record(MemoryObservation observation);
}

class NoopMemoryObserver implements MemoryObserver {
  const NoopMemoryObserver();

  @override
  void record(MemoryObservation observation) {}
}

class CollectingMemoryObserver implements MemoryObserver {
  CollectingMemoryObserver();

  final List<MemoryObservation> records = [];

  @override
  void record(MemoryObservation observation) {
    records.add(observation);
  }
}
