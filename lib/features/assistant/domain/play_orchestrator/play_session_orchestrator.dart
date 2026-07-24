import '../commercial/commercial.dart';
import '../cross_module_insights/cross_module_insights.dart';
import '../daily_operations/daily_operations.dart';
import '../event_brain/event_brain.dart';
import '../event_preparation/event_preparation.dart';
import '../executive_timeline/executive_timeline.dart';
import '../intelligence/intelligence.dart';
import '../lifecycle/lifecycle.dart';
import '../multimodal/multimodal.dart';
import '../proposal/proposal.dart';
import 'play_context.dart';
import 'play_execution.dart';
import 'play_intent.dart';
import 'play_module_id.dart';
import 'play_module_result.dart';
import 'play_observation.dart';
import 'play_plan.dart';
import 'play_plan_kind.dart';
import 'play_session.dart';
import 'play_session_planner.dart';
import 'play_session_status.dart';

/// Handoff from orchestrator to PLAY pipeline / Response Builder.
class PlayOrchestratorHandoff {
  const PlayOrchestratorHandoff({
    required this.session,
    required this.plan,
    required this.execution,
    required this.context,
    this.lifecycleSnapshot,
    this.dailySnapshot,
    this.preparationSnapshot,
    this.brainSnapshot,
    this.proposalSnapshot,
    this.commercialSnapshot,
    this.intelligenceHandoff,
    this.multimodalSnapshot,
    this.executiveTimelineHandoff,
    this.crossModuleInsightsHandoff,
  });

  final PlaySession session;
  final PlayPlan plan;
  final PlayExecution execution;
  final PlayContext context;
  final LifecycleSnapshot? lifecycleSnapshot;
  final DailyOperationSnapshot? dailySnapshot;
  final PreparationSnapshot? preparationSnapshot;
  final EventBrainSnapshot? brainSnapshot;
  final ProposalSnapshot? proposalSnapshot;
  final CommercialSnapshot? commercialSnapshot;
  final OperationalIntelligenceHandoff? intelligenceHandoff;
  final MultimodalSnapshot? multimodalSnapshot;
  final ExecutiveTimelineHandoff? executiveTimelineHandoff;
  final CrossModuleInsightsHandoff? crossModuleInsightsHandoff;

  Map<String, Object?> toDeterministicMap() => {
    'session': session.toDeterministicMap(),
    'plan': plan.toDeterministicMap(),
    'execution': execution.toDeterministicMap(),
    'context': context.toDeterministicMap(),
    'executesActions': false,
    'altersErp': false,
    'createsTask': false,
    'firesSafeAction': false,
  };
}

/// FEATURE-010 — coordinates module consultations; never answers questions.
class LocalPlaySessionOrchestrator {
  LocalPlaySessionOrchestrator({
    LocalPlaySessionPlanner? planner,
    LocalLifecycleFacade? lifecycleFacade,
    LocalDailyOperationsFacade? dailyFacade,
    LocalPreparationFacade? preparationFacade,
    LocalEventBrainFacade? brainFacade,
    LocalProposalFacade? proposalFacade,
    LocalCommercialFacade? commercialFacade,
    LocalIntelligenceFacade? intelligenceFacade,
    LocalMultimodalFacade? multimodalFacade,
    LocalExecutiveTimelineFacade? executiveTimelineFacade,
    LocalCrossModuleInsightsFacade? crossModuleInsightsFacade,
    PlayOrchestratorObserver? observer,
    DateTime Function()? clock,
    this.canPlayOrchestrator = false,
  }) : _planner = planner ?? LocalPlaySessionPlanner(clock: clock),
       _observer = observer ?? const NoopPlayOrchestratorObserver(),
       _clock = clock ?? DateTime.now {
    _lifecycle = lifecycleFacade;
    _daily = dailyFacade;
    _preparation = preparationFacade;
    _brain = brainFacade;
    _proposal = proposalFacade;
    _commercial = commercialFacade;
    _intelligence = intelligenceFacade;
    _multimodal = multimodalFacade;
    _executiveTimeline = executiveTimelineFacade;
    _crossModuleInsights = crossModuleInsightsFacade;
  }

  final bool canPlayOrchestrator;
  final LocalPlaySessionPlanner _planner;
  final PlayOrchestratorObserver _observer;
  final DateTime Function() _clock;
  LocalLifecycleFacade? _lifecycle;
  LocalDailyOperationsFacade? _daily;
  LocalPreparationFacade? _preparation;
  LocalEventBrainFacade? _brain;
  LocalProposalFacade? _proposal;
  LocalCommercialFacade? _commercial;
  LocalIntelligenceFacade? _intelligence;
  LocalMultimodalFacade? _multimodal;
  LocalExecutiveTimelineFacade? _executiveTimeline;
  LocalCrossModuleInsightsFacade? _crossModuleInsights;

  int _sessionStarted = 0;
  int _planBuilt = 0;
  int _modulesExecuted = 0;
  int _contextMerged = 0;
  int _sessionCompleted = 0;
  int _seq = 0;

  LocalPlaySessionPlanner get planner => _planner;

  PlayOrchestratorHandoff? runSession({
    required PlayIntent intent,
    Map<String, Object?> proposedFields = const {},
    String? tool,
    String? correlationId,
  }) {
    if (!canPlayOrchestrator) return null;
    final started = _clock().toUtc();
    _seq++;
    _sessionStarted++;
    var session = PlaySession(
      id: correlationId ?? 'session-$_seq-${started.millisecondsSinceEpoch}',
      startedAt: started,
      status: PlaySessionStatus.started,
      intentId: intent.id,
    );
    _record(tool: tool ?? 'ui.sessionStarted');

    final plan = _planner.buildPlan(intent);
    _planBuilt++;
    session = session.copyWith(
      status: PlaySessionStatus.planning,
      planId: plan.id,
    );
    _record(tool: 'ui.planBuilt');

    session = session.copyWith(status: PlaySessionStatus.executing);
    final results = <PlayModuleResult>[];
    LifecycleSnapshot? lifecycle;
    DailyOperationSnapshot? daily;
    PreparationSnapshot? preparation;
    EventBrainSnapshot? brain;
    ProposalSnapshot? proposal;
    CommercialSnapshot? commercial;
    OperationalIntelligenceHandoff? intelligence;
    MultimodalSnapshot? multimodal;
    ExecutiveTimelineHandoff? executiveTimeline;
    CrossModuleInsightsHandoff? crossModuleInsights;

    final seen = <PlayModuleId>{};
    final steps =
        plan.kind == PlayPlanKind.parallel ? plan.steps : List.of(plan.steps)
          ..sort((a, b) => a.order.compareTo(b.order));

    for (final step in steps) {
      if (seen.contains(step.module)) continue; // never twice
      seen.add(step.module);
      final stepStart = _clock().toUtc();
      try {
        switch (step.module) {
          case PlayModuleId.lifecycle:
            final facade =
                _lifecycle ??
                LocalLifecycleFacade(clock: _clock, canEventLifecycle: true);
            final h = facade.analyze(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              tool: tool,
              enrichFromUpstream: true,
            );
            lifecycle = h.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: lifecycle?.summary.headline,
                details: [
                  if (lifecycle != null)
                    'phase=${lifecycle.lifecycle.currentPhase.labelPt}',
                ],
              ),
            );
          case PlayModuleId.preparation:
            final facade =
                _preparation ??
                LocalPreparationFacade(
                  clock: _clock,
                  canEventPreparation: true,
                );
            final h = facade.analyze(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              tool: tool,
              enrichFromUpstream: false,
            );
            preparation = h.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: preparation?.summary.text,
                details: [
                  if (preparation != null)
                    'readiness=${preparation.readiness.scorePercent}%',
                ],
              ),
            );
          case PlayModuleId.daily:
            final facade =
                _daily ??
                LocalDailyOperationsFacade(
                  clock: _clock,
                  canDailyOperations: true,
                );
            final h = facade.analyze(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              tool: tool,
              enrichFromUpstream: false,
            );
            daily = h.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: daily?.executiveSummary.text,
                details: [if (daily != null) 'alerts=${daily.alerts.length}'],
              ),
            );
          case PlayModuleId.brain:
            final facade =
                _brain ??
                LocalEventBrainFacade(clock: _clock, canEventBrain: true);
            final h = facade.analyze(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              tool: tool,
              enrichFromUpstream: false,
            );
            brain = h.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: brain?.summary.text,
                details: [
                  if (brain != null) 'priorities=${brain.priorities.length}',
                ],
              ),
            );
          case PlayModuleId.proposal:
            final facade =
                _proposal ??
                LocalProposalFacade(clock: _clock, canProposalCopilot: true);
            final h = facade.analyze(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              enrichFromUpstream: false,
            );
            proposal = h.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: proposal?.summary.headline,
                details: [
                  if (proposal != null) 'readiness=${proposal.readiness.score}',
                ],
              ),
            );
          case PlayModuleId.commercial:
            final facade =
                _commercial ??
                LocalCommercialFacade(
                  clock: _clock,
                  canCommercialCopilot: true,
                );
            final h = facade.runPipeline(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              tool: tool,
            );
            commercial = h.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: commercial?.summary.overallSituation,
                details: const [],
              ),
            );
          case PlayModuleId.operational:
            final facade =
                _intelligence ??
                LocalIntelligenceFacade(
                  clock: _clock,
                  canOperationalIntelligence: true,
                );
            intelligence = facade.runPipeline(
              sourceText: intent.sourceText,
              proposedFields: proposedFields,
              sessionId: session.id,
              tool: tool,
            );
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: intelligence.intelligence?.state.overallStatus.labelPt,
                details: const [],
              ),
            );
          case PlayModuleId.multimodal:
            final facade =
                _multimodal ??
                LocalMultimodalFacade(
                  clock: _clock,
                  canMultimodalIntelligence: true,
                );
            final input = MultimodalInput(
              id: 'mm-${session.id}',
              type: MultimodalInputType.photo,
              source: MultimodalSource.conversation,
              providedText: intent.sourceText,
              createdAt: _clock().toUtc(),
              correlationId: session.id,
              metadata: MultimodalMetadata(notes: intent.sourceText),
            );
            final mm = facade.analyze(inputs: [input], tool: tool);
            multimodal = mm.snapshot;
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: multimodal?.summary.overallStatus,
                details: const [],
              ),
            );
          case PlayModuleId.executiveTimeline:
            final facade =
                _executiveTimeline ??
                LocalExecutiveTimelineFacade(
                  clock: _clock,
                  canExecutiveTimeline: true,
                );
            executiveTimeline = facade.build(
              lifecycle: lifecycle,
              preparation: preparation,
              daily: daily,
              brain: brain,
              proposedFields: proposedFields,
              tool: tool,
            );
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: executiveTimeline == null
                    ? 'disabled'
                    : '${executiveTimeline.timeline.entries.length} entradas',
                details: [
                  if (executiveTimeline != null)
                    'sources=${executiveTimeline.timeline.sourcesUsed.map((s) => s.name).join(",")}',
                ],
              ),
            );
          case PlayModuleId.crossModuleInsights:
            final facade =
                _crossModuleInsights ??
                LocalCrossModuleInsightsFacade(
                  clock: _clock,
                  canCrossModuleInsights: true,
                );
            crossModuleInsights = facade.build(
              lifecycle: lifecycle,
              preparation: preparation,
              daily: daily,
              brain: brain,
              commercial: commercial,
              proposal: proposal,
              operational: intelligence,
              executiveTimeline: executiveTimeline?.timeline,
              proposedFields: proposedFields,
              tool: tool,
            );
            results.add(
              _ok(
                step.module,
                stepStart,
                summary: crossModuleInsights == null
                    ? 'disabled'
                    : '${crossModuleInsights.insights.insights.length} insights',
                details: [
                  if (crossModuleInsights != null)
                    'groups=${crossModuleInsights.insights.groups.length}',
                ],
              ),
            );
        }
        _modulesExecuted++;
      } catch (e) {
        results.add(
          PlayModuleResult(
            module: step.module,
            ok: false,
            durationMs: _clock().toUtc().difference(stepStart).inMilliseconds,
            errorLabel: 'module_failed',
          ),
        );
      }
    }
    _record(tool: 'ui.modulesExecuted');

    final finished = _clock().toUtc();
    final execution = PlayExecution(
      id: 'exec-$_seq',
      plan: plan,
      results: results,
      startedAt: started,
      finishedAt: finished,
      totalDurationMs: finished.difference(started).inMilliseconds,
    );

    session = session.copyWith(status: PlaySessionStatus.merged);
    final context = mergeContext(
      execution: execution,
      lifecycle: lifecycle,
      daily: daily,
      preparation: preparation,
      brain: brain,
      proposal: proposal,
      commercial: commercial,
    );
    _contextMerged++;
    _record(tool: 'ui.contextMerged');

    session = session.copyWith(
      status: PlaySessionStatus.completed,
      completedAt: finished,
    );
    _sessionCompleted++;
    _record(started: started, tool: 'ui.sessionCompleted');

    return PlayOrchestratorHandoff(
      session: session,
      plan: plan,
      execution: execution,
      context: context,
      lifecycleSnapshot: lifecycle,
      dailySnapshot: daily,
      preparationSnapshot: preparation,
      brainSnapshot: brain,
      proposalSnapshot: proposal,
      commercialSnapshot: commercial,
      intelligenceHandoff: intelligence,
      multimodalSnapshot: multimodal,
      executiveTimelineHandoff: executiveTimeline,
      crossModuleInsightsHandoff: crossModuleInsights,
    );
  }

  PlayContext mergeContext({
    required PlayExecution execution,
    LifecycleSnapshot? lifecycle,
    DailyOperationSnapshot? daily,
    PreparationSnapshot? preparation,
    EventBrainSnapshot? brain,
    ProposalSnapshot? proposal,
    CommercialSnapshot? commercial,
  }) {
    final summaries = <String>[];
    final priorities = <String>[];
    final risks = <String>[];
    final conflicts = <String>[];
    final readiness = <String>[];
    final agenda = <String>[];
    final insights = <String>[];

    if (lifecycle?.summary.headline != null) {
      summaries.add(lifecycle!.summary.headline);
    }
    if (daily?.executiveSummary.text != null) {
      summaries.add(daily!.executiveSummary.text);
    }
    if (preparation?.summary.text != null) {
      summaries.add(preparation!.summary.text);
      readiness.add(
        '${preparation.readiness.scorePercent}% · ${preparation.readiness.label}',
      );
    }
    if (brain?.summary.text != null) {
      summaries.add(brain!.summary.text);
      for (final p in brain.priorities) {
        priorities.add('${p.impact.labelPt} · ${p.title}');
      }
      for (final r in brain.risks) {
        risks.add('${r.category}: ${r.title}');
      }
      for (final c in brain.conflicts) {
        conflicts.add(c.title);
      }
    }
    if (proposal?.summary.headline != null) {
      summaries.add(proposal!.summary.headline);
      readiness.add('proposal=${proposal.readiness.score}');
    }
    if (commercial?.summary.overallSituation != null) {
      summaries.add(commercial!.summary.overallSituation);
    }
    for (final r in execution.results.where((r) => r.ok && r.summary != null)) {
      insights.add('${r.module.labelPt}: ${r.summary}');
    }
    if (daily != null && daily.eventsToday.isNotEmpty) {
      agenda.add('eventosHoje=${daily.eventsToday.length}');
    }

    return PlayContext(
      summaries: summaries,
      priorities: priorities,
      risks: risks,
      conflicts: conflicts,
      readinessLabels: readiness,
      agendaNotes: agenda,
      insights: insights,
      modulesConsulted: execution.modulesExecuted,
    );
  }

  PlayModuleResult _ok(
    PlayModuleId module,
    DateTime stepStart, {
    String? summary,
    List<String> details = const [],
  }) {
    return PlayModuleResult(
      module: module,
      ok: true,
      durationMs: _clock().toUtc().difference(stepStart).inMilliseconds,
      summary: summary,
      detailLines: details,
    );
  }

  void _record({DateTime? started, String? tool}) {
    final now = _clock().toUtc();
    _observer.record(
      PlayObservation(
        timestamp: now,
        sessionStarted: _sessionStarted,
        planBuilt: _planBuilt,
        modulesExecuted: _modulesExecuted,
        contextMerged: _contextMerged,
        sessionCompleted: _sessionCompleted,
        durationMs: started == null
            ? null
            : now.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
