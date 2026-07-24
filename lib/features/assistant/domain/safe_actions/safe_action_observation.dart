/// CP-9 — safe action orchestration observation (never executes / never persists).
class SafeActionObservation {
  const SafeActionObservation({
    required this.timestamp,
    required this.actionsCreated,
    required this.actionsApproved,
    required this.actionsRejected,
    required this.expiredRequests,
    required this.pendingRequests,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int actionsCreated;
  final int actionsApproved;
  final int actionsRejected;
  final int expiredRequests;
  final int pendingRequests;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'actionsCreated': actionsCreated,
    'actionsApproved': actionsApproved,
    'actionsRejected': actionsRejected,
    'expiredRequests': expiredRequests,
    'pendingRequests': pendingRequests,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class SafeActionObserver {
  void record(SafeActionObservation observation);
}

class NoopSafeActionObserver implements SafeActionObserver {
  const NoopSafeActionObserver();

  @override
  void record(SafeActionObservation observation) {}
}

class CollectingSafeActionObserver implements SafeActionObserver {
  CollectingSafeActionObserver();

  final List<SafeActionObservation> records = [];

  @override
  void record(SafeActionObservation observation) {
    records.add(observation);
  }
}
