import '../commercial/commercial.dart';
import '../context_memory/context_memory.dart';
import '../daily_operations/daily_operations.dart';
import '../event_brain/event_brain.dart';
import '../event_preparation/event_preparation.dart';
import '../executive_timeline/executive_timeline.dart';
import '../intelligence/intelligence.dart';
import '../lifecycle/lifecycle.dart';
import '../proposal/proposal.dart';
import 'cross_module_insights_engine.dart';
import 'cross_module_insights_model.dart';
import 'insight_observation.dart';

/// FEATURE-013 — handoff to PLAY pipeline / debug panel.
class CrossModuleInsightsHandoff {
  const CrossModuleInsightsHandoff({
    required this.insights,
    required this.observation,
    required this.generated,
    required this.grouped,
    required this.ranked,
    required this.viewed,
  });

  final CrossModuleInsights insights;
  final InsightObservation observation;
  final bool generated;
  final bool grouped;
  final bool ranked;
  final bool viewed;

  Map<String, Object?> toDeterministicMap() => {
    'insights': insights.toDeterministicMap(),
    'generated': generated,
    'grouped': grouped,
    'ranked': ranked,
    'viewed': viewed,
    'createsFact': false,
    'altersErp': false,
    'createsTask': false,
    'firesSafeAction': false,
  };
}

/// FEATURE-013 — capability-gated facade (read-only correlation).
class LocalCrossModuleInsightsFacade {
  LocalCrossModuleInsightsFacade({
    this.canCrossModuleInsights = false,
    DateTime Function()? clock,
    LocalCrossModuleInsightsEngine? engine,
    CrossModuleInsightsObserver? observer,
  }) : _clock = clock ?? DateTime.now,
       _engine = engine ?? LocalCrossModuleInsightsEngine(clock: clock),
       _observer = observer ?? const NoopCrossModuleInsightsObserver();

  final bool canCrossModuleInsights;
  final DateTime Function() _clock;
  final LocalCrossModuleInsightsEngine _engine;
  final CrossModuleInsightsObserver _observer;

  int _insightsGenerated = 0;
  int _insightsGrouped = 0;
  int _insightsRanked = 0;
  int _insightsViewed = 0;

  int get insightsGenerated => _insightsGenerated;
  int get insightsGrouped => _insightsGrouped;
  int get insightsRanked => _insightsRanked;
  int get insightsViewed => _insightsViewed;

  CrossModuleInsightsHandoff? build({
    LifecycleSnapshot? lifecycle,
    PreparationSnapshot? preparation,
    DailyOperationSnapshot? daily,
    EventBrainSnapshot? brain,
    CommercialSnapshot? commercial,
    ProposalSnapshot? proposal,
    OperationalIntelligenceHandoff? operational,
    ExecutiveTimeline? executiveTimeline,
    ConversationContext? conversationContext,
    Map<String, Object?> proposedFields = const {},
    String? tool,
    bool markViewed = true,
  }) {
    if (!canCrossModuleInsights) return null;
    final started = _clock().toUtc();
    final pack = _engine.build(
      CrossModuleInsightsBuildInput(
        lifecycle: lifecycle,
        preparation: preparation,
        daily: daily,
        brain: brain,
        commercial: commercial,
        proposal: proposal,
        operational: operational,
        executiveTimeline: executiveTimeline,
        conversationContext: conversationContext,
        proposedFields: proposedFields,
      ),
    );

    _insightsGenerated++;
    if (pack.groups.isNotEmpty) _insightsGrouped++;
    if (pack.insights.isNotEmpty) _insightsRanked++;
    if (markViewed) _insightsViewed++;

    final observation = InsightObservation(
      timestamp: _clock().toUtc(),
      insightsGenerated: _insightsGenerated,
      insightsGrouped: _insightsGrouped,
      insightsRanked: _insightsRanked,
      insightsViewed: _insightsViewed,
      durationMs: _clock().toUtc().difference(started).inMilliseconds,
      tool: tool,
    );
    _observer.record(observation);

    return CrossModuleInsightsHandoff(
      insights: pack,
      observation: observation,
      generated: true,
      grouped: pack.groups.isNotEmpty,
      ranked: pack.insights.isNotEmpty,
      viewed: markViewed,
    );
  }
}
