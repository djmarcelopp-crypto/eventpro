import '../memories/memories.dart';
import 'recommendation.dart';
import 'recommendation_engine.dart';
import 'recommendation_manager.dart';
import 'recommendation_observation.dart';
import 'recommendation_summary.dart';

/// Pipeline handoff with generated operational recommendations.
class OperationalRecommendationHandoff {
  const OperationalRecommendationHandoff({
    required this.memoryHandoff,
    required this.recommendations,
  });

  final OperationalMemoryHandoff memoryHandoff;
  final List<Recommendation> recommendations;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': memoryHandoff.sessionHandoff.session.sessionId,
    'workflowId': memoryHandoff.sessionHandoff.session.workflowId,
    'recommendations': recommendations.length,
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'createsDraft': false,
    'distinctFrom': 'assistant.recommendations',
  };
}

/// CP-11 — Conversation → … → Memory → Recommendation → Usuário.
///
/// Read-only over domains. Never mutates Workflow/Timeline/Draft/Memory.
class LocalRecommendationFacade {
  LocalRecommendationFacade({
    LocalRecommendationEngine? engine,
    LocalRecommendationManager? manager,
    LocalMemoryFacade? memoryFacade,
    RecommendationObserver? observer,
    DateTime Function()? clock,
    this.canOperationalRecommendations = false,
  }) : _engine = engine ?? LocalRecommendationEngine(clock: clock),
       _observer = observer ?? const NoopRecommendationObserver(),
       _clock = clock ?? DateTime.now {
    _manager = manager ?? LocalRecommendationManager(engine: _engine);
    _memory =
        memoryFacade ??
        LocalMemoryFacade(clock: clock, canOperationalMemory: true);
  }

  final bool canOperationalRecommendations;
  final LocalRecommendationEngine _engine;
  late final LocalRecommendationManager _manager;
  late final LocalMemoryFacade _memory;
  final RecommendationObserver _observer;
  final DateTime Function() _clock;

  int _generated = 0;
  int _accepted = 0;
  int _dismissed = 0;
  int _expired = 0;

  LocalRecommendationEngine get engine => _engine;
  LocalRecommendationManager get manager => _manager;

  OperationalRecommendationHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final memoryHandoff = _memory.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.operationalRecommendations',
    );

    final session = memoryHandoff.sessionHandoff.session;
    final workflow = memoryHandoff.sessionHandoff.timelineHandoff.workflow;
    final timeline = memoryHandoff.sessionHandoff.timelineHandoff.entries;

    final recommendations = _engine.generateRecommendations(
      RecommendationGenerateInput(
        session: session,
        workflow: workflow,
        timelineEntries: timeline,
        memories: memoryHandoff.memories,
        capabilityEnabled: canOperationalRecommendations,
      ),
      at: started,
    );
    _generated += recommendations.length;
    _observe(started, tool ?? 'assistant.operationalRecommendations');

    return OperationalRecommendationHandoff(
      memoryHandoff: memoryHandoff,
      recommendations: recommendations,
    );
  }

  List<Recommendation> generateFromInput(
    RecommendationGenerateInput input, {
    String? tool,
  }) {
    final started = _clock().toUtc();
    final list = _engine.generateRecommendations(
      RecommendationGenerateInput(
        session: input.session,
        workflow: input.workflow,
        timelineEntries: input.timelineEntries,
        memories: input.memories,
        capabilityEnabled: canOperationalRecommendations,
      ),
      at: started,
    );
    _generated += list.length;
    _observe(started, tool ?? 'assistant.operationalRecommendations');
    return list;
  }

  Recommendation? acceptRecommendation(String id, {String? tool}) {
    final started = _clock().toUtc();
    final item = _engine.acceptRecommendation(id);
    if (item != null) _accepted++;
    _observe(started, tool ?? 'assistant.acceptRecommendation');
    return item;
  }

  Recommendation? dismissRecommendation(String id, {String? tool}) {
    final started = _clock().toUtc();
    final item = _engine.dismissRecommendation(id);
    if (item != null) _dismissed++;
    _observe(started, tool ?? 'assistant.dismissRecommendation');
    return item;
  }

  List<Recommendation> findRecommendations(
    RecommendationQuery query, {
    String? tool,
  }) {
    final started = _clock().toUtc();
    final list = _engine.findRecommendations(query, at: started);
    _observe(started, tool ?? 'assistant.findRecommendation');
    return list;
  }

  RecommendationSummary recommendationSummary({String? tool}) {
    final started = _clock().toUtc();
    final summary = _engine.summarize(at: started);
    _observe(started, tool ?? 'assistant.recommendationSummary');
    return summary;
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalRecommendations,
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'createsDraft': false,
    'distinctFrom': 'assistant.recommendations',
    'usesExternalAi': false,
  };

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    _expired = _manager.expiredCount(at: ended);
    _observer.record(
      RecommendationObservation(
        timestamp: ended,
        generated: _generated,
        accepted: _accepted,
        dismissed: _dismissed,
        expired: _expired,
        critical: _manager.criticalCount(at: ended),
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
