import '../insights/insights.dart';
import 'intelligence_engine.dart';
import 'intelligence_manager.dart';
import 'intelligence_observation.dart';
import 'intelligence_snapshot.dart';
import 'intelligence_state.dart';
import 'intelligence_summary.dart';
import 'operational_intelligence.dart';

/// Pipeline handoff with consolidated operational intelligence.
class OperationalIntelligenceHandoff {
  const OperationalIntelligenceHandoff({
    required this.insightHandoff,
    required this.intelligence,
  });

  final OperationalInsightHandoff insightHandoff;
  final OperationalIntelligence? intelligence;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': insightHandoff
        .recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .session
        .sessionId,
    'workflowId': insightHandoff
        .recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .session
        .workflowId,
    'hasIntelligence': intelligence != null,
    'overallStatus': intelligence?.state.overallStatus.labelPt,
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
    'createsDraft': false,
    'firesSafeAction': false,
  };
}

/// CP-10 — … → Insight → Operational Intelligence → Usuário.
///
/// Read-only orchestration. Never mutates domains / never creates drafts /
/// never fires Safe Actions.
class LocalIntelligenceFacade {
  LocalIntelligenceFacade({
    LocalOperationalIntelligenceEngine? engine,
    LocalIntelligenceManager? manager,
    LocalInsightFacade? insightFacade,
    IntelligenceObserver? observer,
    DateTime Function()? clock,
    this.canOperationalIntelligence = false,
  }) : _engine = engine ?? LocalOperationalIntelligenceEngine(clock: clock),
       _observer = observer ?? const NoopIntelligenceObserver(),
       _clock = clock ?? DateTime.now {
    _manager = manager ?? LocalIntelligenceManager(engine: _engine);
    _insights =
        insightFacade ??
        LocalInsightFacade(clock: clock, canOperationalInsights: true);
  }

  final bool canOperationalIntelligence;
  final LocalOperationalIntelligenceEngine _engine;
  late final LocalIntelligenceManager _manager;
  late final LocalInsightFacade _insights;
  final IntelligenceObserver _observer;
  final DateTime Function() _clock;

  int _generated = 0;
  int _refreshes = 0;

  LocalOperationalIntelligenceEngine get engine => _engine;
  LocalIntelligenceManager get manager => _manager;

  OperationalIntelligenceHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final insightHandoff = _insights.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.operationalIntelligence',
    );

    OperationalIntelligence? intelligence;
    if (canOperationalIntelligence) {
      final snapshot = _snapshotFrom(insightHandoff, sourceText, started);
      intelligence = _engine.buildOperationalState(snapshot, at: started);
      if (intelligence != null) _generated++;
    }
    _observe(started, tool ?? 'assistant.operationalIntelligence');

    return OperationalIntelligenceHandoff(
      insightHandoff: insightHandoff,
      intelligence: intelligence,
    );
  }

  OperationalIntelligence? refreshOperationalState({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final insightHandoff = _insights.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.refreshOperationalState',
    );
    if (!canOperationalIntelligence) {
      _observe(started, tool ?? 'assistant.refreshOperationalState');
      return null;
    }
    final snapshot = _snapshotFrom(insightHandoff, sourceText, started);
    final item = _engine.refreshOperationalState(snapshot, at: started);
    _refreshes++;
    if (item != null) _generated++;
    _observe(started, tool ?? 'assistant.refreshOperationalState');
    return item;
  }

  List<OperationalIntelligence> findOperationalState(
    OperationalStateQuery query, {
    String? tool,
  }) {
    final started = _clock().toUtc();
    final list = _engine.findOperationalState(query);
    _observe(started, tool ?? 'assistant.findOperationalState');
    return list;
  }

  IntelligenceSummary intelligenceSummary({String? tool}) {
    final started = _clock().toUtc();
    final summary = _engine.summarize(at: started);
    _observe(started, tool ?? 'assistant.intelligenceSummary');
    return summary;
  }

  Map<String, Object?> operationalStatus({String? tool}) {
    final started = _clock().toUtc();
    final latest = _engine.items.values.isEmpty
        ? null
        : _engine.items.values.reduce(
            (a, b) => a.state.generatedAt.isAfter(b.state.generatedAt) ? a : b,
          );
    _observe(started, tool ?? 'assistant.operationalStatus');
    return {
      'enabled': canOperationalIntelligence,
      'overallStatus': latest?.state.overallStatus.labelPt ?? 'HEALTHY',
      'headline': latest?.state.headline ?? 'Estado operacional saudável.',
      'executes': false,
      'persists': false,
      'altersWorkflow': false,
      'createsDraft': false,
      'firesSafeAction': false,
    };
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalIntelligence,
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
    'createsDraft': false,
    'firesSafeAction': false,
    'usesExternalAi': false,
  };

  OperationalIntelligenceSnapshot _snapshotFrom(
    OperationalInsightHandoff insightHandoff,
    String sourceText,
    DateTime at,
  ) {
    final sessionHandoff =
        insightHandoff.recommendationHandoff.memoryHandoff.sessionHandoff;
    final timeline = sessionHandoff.timelineHandoff;
    final safe = timeline.workflowHandoff.safeActionHandoff;
    return OperationalIntelligenceSnapshot(
      generatedAt: at,
      conversationText: sourceText,
      session: sessionHandoff.session,
      context: safe.decisionHandoff.context,
      memories: insightHandoff.recommendationHandoff.memoryHandoff.memories,
      workflow: timeline.workflow,
      timelineEntries: timeline.entries,
      recommendations: insightHandoff.recommendationHandoff.recommendations,
      insights: insightHandoff.insights,
      safeActions: [safe.safeAction],
    );
  }

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      IntelligenceObservation(
        timestamp: ended,
        generated: _generated,
        refreshes: _refreshes,
        criticalStates: _manager.criticalCount(),
        healthyStates: _manager.healthyCount(),
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
