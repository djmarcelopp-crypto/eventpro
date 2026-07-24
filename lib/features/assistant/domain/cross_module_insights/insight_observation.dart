/// FEATURE-013 — counters (never logs message content).
class InsightObservation {
  const InsightObservation({
    required this.timestamp,
    required this.insightsGenerated,
    required this.insightsGrouped,
    required this.insightsRanked,
    required this.insightsViewed,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int insightsGenerated;
  final int insightsGrouped;
  final int insightsRanked;
  final int insightsViewed;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'insightsGenerated': insightsGenerated,
    'insightsGrouped': insightsGrouped,
    'insightsRanked': insightsRanked,
    'insightsViewed': insightsViewed,
    'duration': durationMs,
    'tool': tool,
    'altersModules': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class CrossModuleInsightsObserver {
  void record(InsightObservation observation);
}

class NoopCrossModuleInsightsObserver implements CrossModuleInsightsObserver {
  const NoopCrossModuleInsightsObserver();

  @override
  void record(InsightObservation observation) {}
}

class CollectingCrossModuleInsightsObserver
    implements CrossModuleInsightsObserver {
  CollectingCrossModuleInsightsObserver();

  final List<InsightObservation> records = [];

  @override
  void record(InsightObservation observation) {
    records.add(observation);
  }
}
