/// FEATURE-012 — executive timeline counters (never logs message content).
class TimelineObservation {
  const TimelineObservation({
    required this.timestamp,
    required this.timelineGenerated,
    required this.timelineSorted,
    required this.timelineMerged,
    required this.timelineViewed,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int timelineGenerated;
  final int timelineSorted;
  final int timelineMerged;
  final int timelineViewed;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'timelineGenerated': timelineGenerated,
    'timelineSorted': timelineSorted,
    'timelineMerged': timelineMerged,
    'timelineViewed': timelineViewed,
    'duration': durationMs,
    'tool': tool,
    'altersAgenda': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class ExecutiveTimelineObserver {
  void record(TimelineObservation observation);
}

class NoopExecutiveTimelineObserver implements ExecutiveTimelineObserver {
  const NoopExecutiveTimelineObserver();

  @override
  void record(TimelineObservation observation) {}
}

class CollectingExecutiveTimelineObserver implements ExecutiveTimelineObserver {
  CollectingExecutiveTimelineObserver();

  final List<TimelineObservation> records = [];

  @override
  void record(TimelineObservation observation) {
    records.add(observation);
  }
}
