import '../daily_operations/daily_operations.dart';
import '../event_brain/event_brain.dart';
import '../event_preparation/event_preparation.dart';
import '../lifecycle/lifecycle.dart';
import 'executive_timeline_engine.dart';
import 'executive_timeline_model.dart';
import 'timeline_observation.dart';

/// FEATURE-012 — handoff to PLAY pipeline / debug panel.
class ExecutiveTimelineHandoff {
  const ExecutiveTimelineHandoff({
    required this.timeline,
    required this.observation,
    required this.generated,
    required this.sorted,
    required this.merged,
    required this.viewed,
  });

  final ExecutiveTimeline timeline;
  final TimelineObservation observation;
  final bool generated;
  final bool sorted;
  final bool merged;
  final bool viewed;

  Map<String, Object?> toDeterministicMap() => {
    'timeline': timeline.toDeterministicMap(),
    'generated': generated,
    'sorted': sorted,
    'merged': merged,
    'viewed': viewed,
    'altersAgenda': false,
    'altersLifecycle': false,
    'altersPreparation': false,
    'altersDaily': false,
    'createsFact': false,
    'executes': false,
  };
}

/// FEATURE-012 — capability-gated facade (read-only aggregation).
class LocalExecutiveTimelineFacade {
  LocalExecutiveTimelineFacade({
    this.canExecutiveTimeline = false,
    DateTime Function()? clock,
    LocalExecutiveTimelineEngine? engine,
    ExecutiveTimelineObserver? observer,
  }) : _clock = clock ?? DateTime.now,
       _engine = engine ?? LocalExecutiveTimelineEngine(clock: clock),
       _observer = observer ?? const NoopExecutiveTimelineObserver();

  final bool canExecutiveTimeline;
  final DateTime Function() _clock;
  final LocalExecutiveTimelineEngine _engine;
  final ExecutiveTimelineObserver _observer;

  int _timelineGenerated = 0;
  int _timelineSorted = 0;
  int _timelineMerged = 0;
  int _timelineViewed = 0;

  int get timelineGenerated => _timelineGenerated;
  int get timelineSorted => _timelineSorted;
  int get timelineMerged => _timelineMerged;
  int get timelineViewed => _timelineViewed;

  ExecutiveTimelineHandoff? build({
    LifecycleSnapshot? lifecycle,
    PreparationSnapshot? preparation,
    DailyOperationSnapshot? daily,
    EventBrainSnapshot? brain,
    List<String> agendaLabels = const [],
    Map<String, Object?> proposedFields = const {},
    String? tool,
    bool markViewed = true,
  }) {
    if (!canExecutiveTimeline) return null;
    final started = _clock().toUtc();
    final timeline = _engine.build(
      ExecutiveTimelineBuildInput(
        lifecycle: lifecycle,
        preparation: preparation,
        daily: daily,
        brain: brain,
        agendaLabels: agendaLabels,
        proposedFields: proposedFields,
      ),
    );

    _timelineGenerated++;
    _timelineSorted++;
    final sourceCount = [
      if (lifecycle != null) 1,
      if (preparation != null) 1,
      if (daily != null) 1,
      if (brain != null) 1,
      if (agendaLabels.isNotEmpty ||
          proposedFields['eventsToday'] != null ||
          proposedFields['agenda'] != null)
        1,
    ].length;
    final merged = sourceCount > 1;
    if (merged) _timelineMerged++;
    if (markViewed) _timelineViewed++;

    final observation = TimelineObservation(
      timestamp: _clock().toUtc(),
      timelineGenerated: _timelineGenerated,
      timelineSorted: _timelineSorted,
      timelineMerged: _timelineMerged,
      timelineViewed: _timelineViewed,
      durationMs: _clock().toUtc().difference(started).inMilliseconds,
      tool: tool,
    );
    _observer.record(observation);

    return ExecutiveTimelineHandoff(
      timeline: timeline,
      observation: observation,
      generated: true,
      sorted: true,
      merged: merged,
      viewed: markViewed,
    );
  }
}
