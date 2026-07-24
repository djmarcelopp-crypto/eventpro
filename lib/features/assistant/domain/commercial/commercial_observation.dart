/// FEATURE-001 CP-09 — commercial copilot observation (never executes).
class CommercialObservation {
  const CommercialObservation({
    required this.timestamp,
    required this.contextsGenerated,
    required this.signalsDetected,
    required this.risksDetected,
    required this.opportunitiesDetected,
    required this.summariesGenerated,
    required this.snapshotsGenerated,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int contextsGenerated;
  final int signalsDetected;
  final int risksDetected;
  final int opportunitiesDetected;
  final int summariesGenerated;
  final int snapshotsGenerated;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'contextsGenerated': contextsGenerated,
    'signalsDetected': signalsDetected,
    'risksDetected': risksDetected,
    'opportunitiesDetected': opportunitiesDetected,
    'summariesGenerated': summariesGenerated,
    'snapshotsGenerated': snapshotsGenerated,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class CommercialObserver {
  void record(CommercialObservation observation);
}

class NoopCommercialObserver implements CommercialObserver {
  const NoopCommercialObserver();

  @override
  void record(CommercialObservation observation) {}
}

class CollectingCommercialObserver implements CommercialObserver {
  CollectingCommercialObserver();

  final List<CommercialObservation> records = [];

  @override
  void record(CommercialObservation observation) {
    records.add(observation);
  }
}
