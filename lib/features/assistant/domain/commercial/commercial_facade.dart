import '../intelligence/intelligence.dart';
import 'commercial_context.dart';
import 'commercial_engine.dart';
import 'commercial_manager.dart';
import 'commercial_observation.dart';
import 'commercial_opportunity.dart';
import 'commercial_risk.dart';
import 'commercial_signal.dart';
import 'commercial_snapshot.dart';
import 'commercial_summary.dart';

/// Pipeline handoff ending at Commercial Copilot (read-only).
class CommercialCopilotHandoff {
  const CommercialCopilotHandoff({
    required this.intelligenceHandoff,
    required this.snapshot,
  });

  final OperationalIntelligenceHandoff intelligenceHandoff;
  final CommercialSnapshot? snapshot;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': intelligenceHandoff
        .insightHandoff
        .recommendationHandoff
        .memoryHandoff
        .sessionHandoff
        .session
        .sessionId,
    'hasSnapshot': snapshot != null,
    'signals': snapshot?.signals.length ?? 0,
    'risks': snapshot?.risks.length ?? 0,
    'opportunities': snapshot?.opportunities.length ?? 0,
    'executes': false,
    'persists': false,
    'createsDraft': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}

/// CP-11 — … → Operational Intelligence → Commercial Copilot → Usuário.
///
/// Read-only business module. Never executes / never writes ERP /
/// never creates quotes, contracts, drafts or Safe Actions.
class LocalCommercialFacade {
  LocalCommercialFacade({
    LocalCommercialEngine? engine,
    LocalCommercialManager? manager,
    LocalIntelligenceFacade? intelligenceFacade,
    CommercialObserver? observer,
    DateTime Function()? clock,
    this.canCommercialCopilot = false,
  }) : _engine = engine ?? LocalCommercialEngine(clock: clock),
       _observer = observer ?? const NoopCommercialObserver(),
       _clock = clock ?? DateTime.now {
    _manager = manager ?? LocalCommercialManager(engine: _engine);
    _intelligence =
        intelligenceFacade ??
        LocalIntelligenceFacade(clock: clock, canOperationalIntelligence: true);
  }

  final bool canCommercialCopilot;
  final LocalCommercialEngine _engine;
  late final LocalCommercialManager _manager;
  late final LocalIntelligenceFacade _intelligence;
  final CommercialObserver _observer;
  final DateTime Function() _clock;

  int _contexts = 0;
  int _signals = 0;
  int _risks = 0;
  int _opportunities = 0;
  int _summaries = 0;
  int _snapshots = 0;

  LocalCommercialEngine get engine => _engine;
  LocalCommercialManager get manager => _manager;

  CommercialCopilotHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final intelligenceHandoff = _intelligence.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.commercialContext',
    );

    CommercialSnapshot? snapshot;
    if (canCommercialCopilot) {
      snapshot = _buildFromHandoff(
        intelligenceHandoff,
        sourceText: sourceText,
        proposedFields: proposedFields,
        at: started,
      );
    }
    _observe(started, tool ?? 'assistant.commercialContext');

    return CommercialCopilotHandoff(
      intelligenceHandoff: intelligenceHandoff,
      snapshot: snapshot,
    );
  }

  CommercialContext? commercialContext({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final handoff = runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.commercialContext',
    );
    return handoff.snapshot?.context;
  }

  CommercialSummary? commercialSummary({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final handoff = runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.commercialSummary',
    );
    return handoff.snapshot?.summary;
  }

  List<CommercialSignal> commercialSignals({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final handoff = runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.commercialSignals',
    );
    return handoff.snapshot?.signals ?? const [];
  }

  List<CommercialRisk> commercialRisks({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final handoff = runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.commercialRisks',
    );
    return handoff.snapshot?.risks ?? const [];
  }

  List<CommercialOpportunity> commercialOpportunities({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final handoff = runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.commercialOpportunities',
    );
    return handoff.snapshot?.opportunities ?? const [];
  }

  Map<String, Object?> statusMap() => {
    'enabled': canCommercialCopilot,
    'executes': false,
    'persists': false,
    'createsDraft': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
    'usesExternalAi': false,
  };

  CommercialSnapshot? _buildFromHandoff(
    OperationalIntelligenceHandoff intelligenceHandoff, {
    required String sourceText,
    required Map<String, Object?> proposedFields,
    required DateTime at,
  }) {
    final insight = intelligenceHandoff.insightHandoff;
    final session =
        insight.recommendationHandoff.memoryHandoff.sessionHandoff.session;
    final memories = insight.recommendationHandoff.memoryHandoff.memories;
    final snap = _engine.buildSnapshot(
      CommercialAnalyzeInput(
        sourceText: sourceText,
        proposedFields: proposedFields,
        recommendations: insight.recommendationHandoff.recommendations,
        insights: insight.insights,
        sessionId: session.sessionId,
        workflowId: session.workflowId,
        correlationId: session.correlationId,
        memoryIds: memories.map((m) => m.memoryId).toList(),
        capabilityEnabled: true,
      ),
      at: at,
    );
    if (snap == null) return null;
    _contexts++;
    _signals += snap.signals.length;
    _risks += snap.risks.length;
    _opportunities += snap.opportunities.length;
    _summaries++;
    _snapshots++;
    return snap;
  }

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      CommercialObservation(
        timestamp: ended,
        contextsGenerated: _contexts,
        signalsDetected: _signals,
        risksDetected: _risks,
        opportunitiesDetected: _opportunities,
        summariesGenerated: _summaries,
        snapshotsGenerated: _snapshots,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
