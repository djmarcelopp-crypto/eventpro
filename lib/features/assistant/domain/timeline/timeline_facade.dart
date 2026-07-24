import '../workflows/workflow.dart';
import '../workflows/workflow_facade.dart';
import 'timeline_engine.dart';
import 'timeline_entry.dart';
import 'timeline_event.dart';
import 'timeline_observation.dart';
import 'timeline_summary.dart';
import 'timeline_type.dart';

/// Pipeline handoff that also recorded operational timeline entries.
class OperationalTimelineHandoff {
  const OperationalTimelineHandoff({
    required this.workflowHandoff,
    required this.entries,
    required this.correlationId,
  });

  final OperationalWorkflowHandoff workflowHandoff;
  final List<TimelineEntry> entries;
  final String correlationId;

  OperationalWorkflow get workflow => workflowHandoff.workflow;

  Map<String, Object?> toDeterministicMap() => {
    'correlationId': correlationId,
    'workflowId': workflow.id,
    'entries': entries.length,
    'executes': false,
    'persists': false,
    'appendOnly': true,
    'replacesAudit': false,
  };
}

/// CP-9 — facade: Conversation → Workflow → Timeline → Goal…Safe Action.
///
/// Append-only operational memory. Never executes / never persists ERP.
/// Delegates append to [LocalWorkflowFacade] when capability is enabled.
class LocalTimelineFacade {
  LocalTimelineFacade({
    LocalTimelineEngine? engine,
    LocalWorkflowFacade? workflowFacade,
    TimelineObserver? observer,
    DateTime Function()? clock,
    this.canOperationalTimeline = false,
  }) : _engine = engine ?? LocalTimelineEngine(clock: clock),
       _observer = observer ?? const NoopTimelineObserver(),
       _clock = clock ?? DateTime.now {
    _workflows =
        workflowFacade ??
        LocalWorkflowFacade(
          clock: clock,
          canOperationalWorkflow: true,
          canOperationalTimeline: canOperationalTimeline,
          timelineEngine: _engine,
        );
  }

  final bool canOperationalTimeline;
  final LocalTimelineEngine _engine;
  late final LocalWorkflowFacade _workflows;
  final TimelineObserver _observer;
  final DateTime Function() _clock;

  LocalTimelineEngine get engine => _engine;

  /// Runs workflow pipeline; append happens inside WorkflowFacade when enabled.
  OperationalTimelineHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final started = _clock().toUtc();
    final workflowHandoff = _workflows.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.timeline',
    );
    _observe(started, tool ?? 'assistant.timeline');
    return OperationalTimelineHandoff(
      workflowHandoff: workflowHandoff,
      entries: workflowHandoff.timelineEntries,
      correlationId: workflowHandoff.workflow.id,
    );
  }

  TimelineEntry? append(TimelineEvent event, {String? tool}) {
    final started = _clock().toUtc();
    final entry = _engine.append(
      TimelineEngineAppendInput(
        event: event,
        capabilityEnabled: canOperationalTimeline,
      ),
      at: started,
    );
    _observe(started, tool ?? 'assistant.timeline');
    return entry;
  }

  List<TimelineEntry> timeline({String? correlationId, String? tool}) {
    final started = _clock().toUtc();
    final list = _engine.entries(correlationId: correlationId);
    _observe(started, tool ?? 'assistant.timeline');
    return list;
  }

  TimelineSummary timelineSummary({String? correlationId, String? tool}) {
    final started = _clock().toUtc();
    final summary = _engine.summarize(correlationId: correlationId);
    _observe(started, tool ?? 'assistant.timelineSummary');
    return summary;
  }

  TimelineEntry? lastActivity({String? correlationId, String? tool}) {
    final started = _clock().toUtc();
    final list = _engine.entries(correlationId: correlationId);
    _observe(started, tool ?? 'assistant.lastActivity');
    return list.isEmpty ? null : list.last;
  }

  List<TimelineEntry> workflowHistory({
    required String workflowId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final list = _engine.entries(correlationId: workflowId);
    _observe(started, tool ?? 'assistant.workflowHistory');
    return list;
  }

  List<TimelineEntry> timelineEvents({
    String? correlationId,
    TimelineType? type,
    String? tool,
  }) {
    final started = _clock().toUtc();
    var list = _engine.entries(correlationId: correlationId);
    if (type != null) {
      list = list.where((e) => e.type == type).toList(growable: false);
    }
    _observe(started, tool ?? 'assistant.timelineEvents');
    return list;
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalTimeline,
    'executes': false,
    'persists': false,
    'appendOnly': true,
    'replacesAudit': false,
    'usesExternalAi': false,
  };

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    final all = _engine.entries();
    _observer.record(
      TimelineObservation(
        timestamp: ended,
        entries: all.length,
        workflowEvents: all
            .where((e) => e.type == TimelineType.workflow)
            .length,
        decisionEvents: all
            .where((e) => e.type == TimelineType.decision)
            .length,
        draftEvents: all.where((e) => e.type == TimelineType.draft).length,
        safeActionEvents: all
            .where((e) => e.type == TimelineType.safeAction)
            .length,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
