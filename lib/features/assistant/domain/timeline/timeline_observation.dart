/// CP-7 — operational timeline observation (never executes / never persists).
class TimelineObservation {
  const TimelineObservation({
    required this.timestamp,
    required this.entries,
    required this.workflowEvents,
    required this.decisionEvents,
    required this.draftEvents,
    required this.safeActionEvents,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int entries;
  final int workflowEvents;
  final int decisionEvents;
  final int draftEvents;
  final int safeActionEvents;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'entries': entries,
    'workflowEvents': workflowEvents,
    'decisionEvents': decisionEvents,
    'draftEvents': draftEvents,
    'safeActionEvents': safeActionEvents,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class TimelineObserver {
  void record(TimelineObservation observation);
}

class NoopTimelineObserver implements TimelineObserver {
  const NoopTimelineObserver();

  @override
  void record(TimelineObservation observation) {}
}

class CollectingTimelineObserver implements TimelineObserver {
  CollectingTimelineObserver();

  final List<TimelineObservation> records = [];

  @override
  void record(TimelineObservation observation) {
    records.add(observation);
  }
}
