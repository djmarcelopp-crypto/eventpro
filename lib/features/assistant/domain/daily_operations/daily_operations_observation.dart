/// FEATURE-006 — daily operations counters (never logs message content).
class DailyOperationsObservation {
  const DailyOperationsObservation({
    required this.timestamp,
    required this.dailyOpened,
    required this.dailySummaryViewed,
    required this.alertsViewed,
    required this.prioritiesViewed,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int dailyOpened;
  final int dailySummaryViewed;
  final int alertsViewed;
  final int prioritiesViewed;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'dailyOpened': dailyOpened,
    'dailySummaryViewed': dailySummaryViewed,
    'alertsViewed': alertsViewed,
    'prioritiesViewed': prioritiesViewed,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class DailyOperationsObserver {
  void record(DailyOperationsObservation observation);
}

class NoopDailyOperationsObserver implements DailyOperationsObserver {
  const NoopDailyOperationsObserver();

  @override
  void record(DailyOperationsObservation observation) {}
}

class CollectingDailyOperationsObserver implements DailyOperationsObserver {
  CollectingDailyOperationsObserver();

  final List<DailyOperationsObservation> records = [];

  @override
  void record(DailyOperationsObservation observation) {
    records.add(observation);
  }
}
