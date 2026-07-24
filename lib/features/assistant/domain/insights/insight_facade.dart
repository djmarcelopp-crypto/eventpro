import '../recommendations/recommendations.dart';
import 'insight.dart';
import 'insight_engine.dart';
import 'insight_manager.dart';
import 'insight_observation.dart';
import 'insight_summary.dart';

/// Pipeline handoff with generated operational insights.
class OperationalInsightHandoff {
  const OperationalInsightHandoff({
    required this.recommendationHandoff,
    required this.insights,
  });

  final OperationalRecommendationHandoff recommendationHandoff;
  final List<Insight> insights;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId':
        recommendationHandoff.memoryHandoff.sessionHandoff.session.sessionId,
    'workflowId':
        recommendationHandoff.memoryHandoff.sessionHandoff.session.workflowId,
    'insights': insights.length,
    'executes': false,
    'persists': false,
    'recommends': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
    'distinctFrom': 'assistant.insights',
  };
}

/// CP-11 — … → Recommendation → Insight → Usuário.
///
/// Read-only over domains. Never mutates Workflow/Timeline/Memory/Recommendations.
class LocalInsightFacade {
  LocalInsightFacade({
    LocalInsightEngine? engine,
    LocalInsightManager? manager,
    LocalRecommendationFacade? recommendationFacade,
    InsightObserver? observer,
    DateTime Function()? clock,
    this.canOperationalInsights = false,
  }) : _engine = engine ?? LocalInsightEngine(clock: clock),
       _observer = observer ?? const NoopInsightObserver(),
       _clock = clock ?? DateTime.now {
    _manager = manager ?? LocalInsightManager(engine: _engine);
    _recommendations =
        recommendationFacade ??
        LocalRecommendationFacade(
          clock: clock,
          canOperationalRecommendations: true,
        );
  }

  final bool canOperationalInsights;
  final LocalInsightEngine _engine;
  late final LocalInsightManager _manager;
  late final LocalRecommendationFacade _recommendations;
  final InsightObserver _observer;
  final DateTime Function() _clock;

  int _generated = 0;
  int _dismissed = 0;

  LocalInsightEngine get engine => _engine;
  LocalInsightManager get manager => _manager;

  OperationalInsightHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final recommendationHandoff = _recommendations.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.operationalInsights',
    );

    final session = recommendationHandoff.memoryHandoff.sessionHandoff.session;
    final workflow = recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .timelineHandoff
        .workflow;
    final timeline = recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .timelineHandoff
        .entries;
    final memories = recommendationHandoff.memoryHandoff.memories;

    final insights = _engine.generateInsights(
      InsightGenerateInput(
        session: session,
        workflow: workflow,
        timelineEntries: timeline,
        memories: memories,
        recommendations: recommendationHandoff.recommendations,
        capabilityEnabled: canOperationalInsights,
      ),
      at: started,
    );
    _generated += insights.length;
    _observe(started, tool ?? 'assistant.operationalInsights');

    return OperationalInsightHandoff(
      recommendationHandoff: recommendationHandoff,
      insights: insights,
    );
  }

  List<Insight> findInsights(InsightQuery query, {String? tool}) {
    final started = _clock().toUtc();
    final list = _engine.findInsights(query);
    _observe(started, tool ?? 'assistant.findInsight');
    return list;
  }

  Insight? dismissInsight(String insightId, {String? tool}) {
    final started = _clock().toUtc();
    final item = _engine.dismissInsight(insightId, at: started);
    if (item != null) _dismissed++;
    _observe(started, tool ?? 'assistant.dismissInsight');
    return item;
  }

  List<Insight> refreshInsights({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final recommendationHandoff = _recommendations.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.refreshInsights',
    );
    final session = recommendationHandoff.memoryHandoff.sessionHandoff.session;
    final workflow = recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .timelineHandoff
        .workflow;
    final timeline = recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .timelineHandoff
        .entries;
    final memories = recommendationHandoff.memoryHandoff.memories;

    final insights = _engine.refreshInsights(
      InsightGenerateInput(
        session: session,
        workflow: workflow,
        timelineEntries: timeline,
        memories: memories,
        recommendations: recommendationHandoff.recommendations,
        capabilityEnabled: canOperationalInsights,
      ),
      at: started,
    );
    _generated += insights.length;
    _observe(started, tool ?? 'assistant.refreshInsights');
    return insights;
  }

  InsightSummary insightSummary({String? tool}) {
    final started = _clock().toUtc();
    final summary = _engine.summarize(at: started);
    _observe(started, tool ?? 'assistant.insightSummary');
    return summary;
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalInsights,
    'executes': false,
    'persists': false,
    'recommends': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
    'distinctFrom': 'assistant.insights',
    'usesExternalAi': false,
  };

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      InsightObservation(
        timestamp: ended,
        generated: _generated,
        dismissed: _dismissed,
        critical: _manager.criticalCount(),
        warning: _manager.warningCount(),
        active: _manager.activeCount(),
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
