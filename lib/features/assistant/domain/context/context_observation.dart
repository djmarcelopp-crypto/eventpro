/// CP-8 — context observation (ephemeral; no ERP persistence).
class ContextObservation {
  const ContextObservation({
    required this.timestamp,
    required this.entitiesTracked,
    required this.activeGoal,
    required this.activeDraft,
    required this.pendingItems,
    required this.status,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int entitiesTracked;
  final String? activeGoal;
  final String? activeDraft;
  final List<String> pendingItems;
  final String status;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'entitiesTracked': entitiesTracked,
    'activeGoal': activeGoal,
    'activeDraft': activeDraft,
    'pendingItems': pendingItems,
    'status': status,
    'duration': durationMs,
    'tool': tool,
    'persists': false,
    'executes': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class ContextObserver {
  void record(ContextObservation observation);
}

class NoopContextObserver implements ContextObserver {
  const NoopContextObserver();

  @override
  void record(ContextObservation observation) {}
}

class CollectingContextObserver implements ContextObserver {
  CollectingContextObserver();

  final List<ContextObservation> records = [];

  @override
  void record(ContextObservation observation) {
    records.add(observation);
  }
}
