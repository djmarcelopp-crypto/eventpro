/// FEATURE-010 — orchestrator counters (never logs message content).
class PlayObservation {
  const PlayObservation({
    required this.timestamp,
    required this.sessionStarted,
    required this.planBuilt,
    required this.modulesExecuted,
    required this.contextMerged,
    required this.sessionCompleted,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int sessionStarted;
  final int planBuilt;
  final int modulesExecuted;
  final int contextMerged;
  final int sessionCompleted;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'sessionStarted': sessionStarted,
    'planBuilt': planBuilt,
    'modulesExecuted': modulesExecuted,
    'contextMerged': contextMerged,
    'sessionCompleted': sessionCompleted,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class PlayOrchestratorObserver {
  void record(PlayObservation observation);
}

class NoopPlayOrchestratorObserver implements PlayOrchestratorObserver {
  const NoopPlayOrchestratorObserver();

  @override
  void record(PlayObservation observation) {}
}

class CollectingPlayOrchestratorObserver implements PlayOrchestratorObserver {
  CollectingPlayOrchestratorObserver();

  final List<PlayObservation> records = [];

  @override
  void record(PlayObservation observation) {
    records.add(observation);
  }
}
