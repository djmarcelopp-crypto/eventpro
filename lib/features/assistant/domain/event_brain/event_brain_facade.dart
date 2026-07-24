import '../commercial/commercial.dart';
import '../daily_operations/daily_operations.dart';
import '../event_preparation/event_preparation.dart';
import '../intelligence/intelligence.dart';
import '../lifecycle/lifecycle.dart';
import '../proposal/proposal.dart';
import '../timeline/timeline.dart';
import '../workflows/workflows.dart';
import 'event_brain_engine.dart';
import 'event_brain_snapshot.dart';
import 'executive_impact.dart';
import 'executive_observation.dart';

/// Pipeline handoff ending at Event Brain (read-only Decision Center).
class EventBrainHandoff {
  const EventBrainHandoff({
    required this.snapshot,
    this.lifecycleSnapshot,
    this.dailySnapshot,
    this.preparationSnapshot,
    this.proposalSnapshot,
    this.commercialSnapshot,
    this.intelligenceHandoff,
  });

  final EventBrainSnapshot? snapshot;
  final LifecycleSnapshot? lifecycleSnapshot;
  final DailyOperationSnapshot? dailySnapshot;
  final PreparationSnapshot? preparationSnapshot;
  final ProposalSnapshot? proposalSnapshot;
  final CommercialSnapshot? commercialSnapshot;
  final OperationalIntelligenceHandoff? intelligenceHandoff;

  Map<String, Object?> toDeterministicMap() => {
    'hasSnapshot': snapshot != null,
    'priorities': snapshot?.priorities.length ?? 0,
    'risks': snapshot?.risks.length ?? 0,
    'conflicts': snapshot?.conflicts.length ?? 0,
    'opportunities': snapshot?.opportunities.length ?? 0,
    'executes': false,
    'altersErp': false,
    'createsTask': false,
    'movesAgenda': false,
    'movesWorkflow': false,
    'firesSafeAction': false,
  };
}

/// FEATURE-009 facade — consolidates upstream copilots; never writes.
class LocalEventBrainFacade {
  LocalEventBrainFacade({
    LocalEventBrainEngine? engine,
    LocalLifecycleFacade? lifecycleFacade,
    LocalDailyOperationsFacade? dailyFacade,
    LocalPreparationFacade? preparationFacade,
    LocalProposalFacade? proposalFacade,
    LocalCommercialFacade? commercialFacade,
    LocalIntelligenceFacade? intelligenceFacade,
    LocalWorkflowFacade? workflowFacade,
    LocalTimelineFacade? timelineFacade,
    ExecutiveObserver? observer,
    DateTime Function()? clock,
    this.canEventBrain = false,
  }) : _engine = engine ?? LocalEventBrainEngine(clock: clock),
       _observer = observer ?? const NoopExecutiveObserver(),
       _clock = clock ?? DateTime.now {
    _lifecycle = lifecycleFacade;
    _daily = dailyFacade;
    _preparation = preparationFacade;
    _proposal = proposalFacade;
    _commercial = commercialFacade;
    _intelligence = intelligenceFacade;
    _workflow = workflowFacade;
    _timeline = timelineFacade;
  }

  final bool canEventBrain;
  final LocalEventBrainEngine _engine;
  final ExecutiveObserver _observer;
  final DateTime Function() _clock;
  LocalLifecycleFacade? _lifecycle;
  LocalDailyOperationsFacade? _daily;
  LocalPreparationFacade? _preparation;
  LocalProposalFacade? _proposal;
  LocalCommercialFacade? _commercial;
  LocalIntelligenceFacade? _intelligence;
  LocalWorkflowFacade? _workflow;
  LocalTimelineFacade? _timeline;

  int _opened = 0;
  int _summary = 0;
  int _priorities = 0;
  int _risks = 0;
  int _conflicts = 0;
  int _opportunities = 0;
  int _recommendations = 0;

  LocalEventBrainEngine get engine => _engine;

  void markOpened() {
    _opened++;
    _record(tool: 'ui.executiveOpened');
  }

  void markSummaryViewed() {
    _summary++;
    _record(tool: 'ui.summaryViewed');
  }

  void markPrioritiesViewed() {
    _priorities++;
    _record(tool: 'ui.prioritiesViewed');
  }

  void markRisksViewed() {
    _risks++;
    _record(tool: 'ui.risksViewed');
  }

  void markConflictsViewed() {
    _conflicts++;
    _record(tool: 'ui.conflictsViewed');
  }

  void markOpportunitiesViewed() {
    _opportunities++;
    _record(tool: 'ui.opportunitiesViewed');
  }

  void markRecommendationsViewed() {
    _recommendations++;
    _record(tool: 'ui.recommendationsViewed');
  }

  void recordPanelViews({
    required bool hasPriorities,
    required bool hasRisks,
    required bool hasConflicts,
    required bool hasOpportunities,
    required bool hasRecommendations,
  }) {
    _opened++;
    _summary++;
    if (hasPriorities) _priorities++;
    if (hasRisks) _risks++;
    if (hasConflicts) _conflicts++;
    if (hasOpportunities) _opportunities++;
    if (hasRecommendations) _recommendations++;
    _record(tool: 'ui.executivePanel');
  }

  EventBrainHandoff analyze({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
    bool enrichFromUpstream = true,
  }) {
    final started = _clock().toUtc();
    final fields = Map<String, Object?>.from(proposedFields);
    final sources = <String>[];

    LifecycleSnapshot? lifecycle;
    DailyOperationSnapshot? daily;
    PreparationSnapshot? preparation;
    ProposalSnapshot? proposal;
    CommercialSnapshot? commercial;
    OperationalIntelligenceHandoff? intelligence;

    var lifeReady = false;
    var prepBlocked = false;
    var prepReady = false;
    String? lifePhase;
    String? lifeHealth;
    String? prepLabel;
    int? prepScore;
    var proposalReady = false;
    var hasContract = false;
    var agendaMeeting = false;
    var hasVenue = fields['local'] != null || fields['venue'] != null;
    int? activeEvents;
    int? attention;
    final priorityHints =
        <
          ({String title, String origin, String reason, ExecutiveImpact impact})
        >[];
    final riskHints =
        <({String category, String title, String origin, String reason})>[];
    final opportunityHints = <({String title, String origin, String reason})>[];
    final criticalHints = <String>[];

    if (enrichFromUpstream) {
      try {
        final life =
            _lifecycle ??
            LocalLifecycleFacade(clock: _clock, canEventLifecycle: true);
        final lh = life.analyze(
          sourceText: sourceText,
          proposedFields: fields,
          sessionId: sessionId,
          tool: tool ?? 'assistant.operationalIntelligence',
          enrichFromUpstream: true,
        );
        lifecycle = lh.snapshot;
        proposal ??= lh.proposalSnapshot;
        commercial ??= lh.commercialSnapshot;
        intelligence ??= lh.intelligenceHandoff;
        if (lifecycle != null) {
          sources.add('Lifecycle');
          lifePhase = lifecycle.lifecycle.currentPhase.labelPt;
          lifeHealth = lifecycle.health.level.labelPt;
          lifeReady =
              lifeHealth == 'GOOD' ||
              lifeHealth == 'EXCELLENT' ||
              lifecycle.blockers.isEmpty;
          for (final b in lifecycle.blockers) {
            riskHints.add((
              category: _riskCategory(b.title),
              title: b.title,
              origin: 'Lifecycle',
              reason: b.reason,
            ));
            if (b.severity == 'CRITICAL' || b.severity == 'WARNING') {
              criticalHints.add(b.title);
              priorityHints.add((
                title: b.title,
                origin: 'Lifecycle',
                reason: b.reason,
                impact: b.severity == 'CRITICAL'
                    ? ExecutiveImpact.critical
                    : ExecutiveImpact.high,
              ));
            }
          }
        }
      } catch (_) {}

      try {
        final dailyFacade =
            _daily ??
            LocalDailyOperationsFacade(clock: _clock, canDailyOperations: true);
        final dh = dailyFacade.analyze(
          sourceText: sourceText,
          proposedFields: fields,
          sessionId: sessionId,
          tool: tool,
          enrichFromUpstream: false,
        );
        daily = dh.snapshot;
        if (daily != null) {
          sources.add('DailyOperations');
          activeEvents = daily.eventsToday.length;
          attention = daily.priorities
              .where(
                (p) =>
                    p.level.labelPt == 'CRITICAL' || p.level.labelPt == 'HIGH',
              )
              .length;
          for (final p in daily.priorities) {
            priorityHints.add((
              title: p.title,
              origin: 'DailyOperations',
              reason: p.justification,
              impact: switch (p.level.labelPt) {
                'CRITICAL' => ExecutiveImpact.critical,
                'HIGH' => ExecutiveImpact.high,
                'MEDIUM' => ExecutiveImpact.medium,
                _ => ExecutiveImpact.low,
              },
            ));
          }
          for (final a in daily.alerts) {
            riskHints.add((
              category: _riskCategory(a.title),
              title: a.title,
              origin: 'DailyOperations',
              reason: a.reason,
            ));
          }
        }
      } catch (_) {}

      try {
        final prepFacade =
            _preparation ??
            LocalPreparationFacade(clock: _clock, canEventPreparation: true);
        final ph = prepFacade.analyze(
          sourceText: sourceText,
          proposedFields: fields,
          sessionId: sessionId,
          tool: tool,
          enrichFromUpstream: false,
        );
        preparation = ph.snapshot;
        if (preparation != null) {
          sources.add('Preparation');
          prepLabel = preparation.readiness.label;
          prepScore = preparation.readiness.scorePercent;
          prepBlocked = prepLabel == 'BLOCKED';
          prepReady = prepLabel == 'READY';
          for (final issue in preparation.issues) {
            riskHints.add((
              category: issue.category?.labelPt ?? _riskCategory(issue.title),
              title: issue.title,
              origin: 'Preparation',
              reason: issue.reason,
            ));
          }
          if (prepReady) {
            opportunityHints.add((
              title: 'Evento pronto para montagem',
              origin: 'Preparation',
              reason: 'Ready Check indica prontidão conhecida.',
            ));
          }
        }
      } catch (_) {}

      if (_proposal != null || proposal == null) {
        try {
          final pf =
              _proposal ??
              LocalProposalFacade(clock: _clock, canProposalCopilot: true);
          proposal = pf
              .analyze(
                sourceText: sourceText,
                proposedFields: fields,
                sessionId: sessionId,
                enrichFromUpstream: false,
              )
              .snapshot;
          if (proposal != null) {
            sources.add('Proposal');
            proposalReady = proposal.readiness.score >= 70;
            if (proposalReady) {
              opportunityHints.add((
                title: 'Evento pronto para proposta',
                origin: 'Proposal',
                reason: 'Readiness comercial conhecido está elevado.',
              ));
            }
          }
        } catch (_) {}
      }

      if (_commercial != null || commercial == null) {
        try {
          final cf =
              _commercial ??
              LocalCommercialFacade(clock: _clock, canCommercialCopilot: true);
          commercial = cf
              .runPipeline(
                sourceText: sourceText,
                proposedFields: fields,
                sessionId: sessionId,
                tool: tool,
              )
              .snapshot;
          if (commercial != null) sources.add('Commercial');
        } catch (_) {}
      }

      if (_intelligence != null || intelligence == null) {
        try {
          final inf =
              _intelligence ??
              LocalIntelligenceFacade(
                clock: _clock,
                canOperationalIntelligence: true,
              );
          intelligence = inf.runPipeline(
            sourceText: sourceText,
            proposedFields: fields,
            sessionId: sessionId,
            tool: tool,
          );
          sources.add('OperationalIntelligence');
        } catch (_) {}
      }

      try {
        _workflow?.runPipeline(
          sourceText: sourceText,
          proposedFields: fields,
          tool: tool ?? 'assistant.operationalIntelligence',
        );
        sources.add('Workflow');
      } catch (_) {}
      try {
        _timeline?.runPipeline(
          sourceText: sourceText,
          proposedFields: fields,
          tool: tool ?? 'assistant.operationalIntelligence',
        );
        sources.add('Timeline');
      } catch (_) {}
    }

    // Agenda / contract hints from known fields only (never invent).
    final lower = sourceText.toLowerCase();
    agendaMeeting =
        agendaMeeting ||
        fields['agendaReuniao'] == true ||
        lower.contains('agenda marca reunião') ||
        lower.contains('agenda marca reuniao');
    hasContract =
        fields['hasContract'] == true ||
        fields['contrato'] != null ||
        lower.contains('contrato assinado');
    hasVenue =
        hasVenue ||
        fields['localConfirmado'] == true ||
        lower.contains('local confirmado');

    if (agendaMeeting) sources.add('Agenda');

    EventBrainSnapshot? snapshot;
    if (canEventBrain) {
      snapshot = _engine.buildSnapshot(
        EventBrainAnalyzeInput(
          sourceText: sourceText,
          proposedFields: fields,
          upstream: EventBrainUpstreamSignals(
            lifecyclePhase: lifePhase,
            lifecycleHealth: lifeHealth,
            lifecycleReady: lifeReady,
            preparationLabel: prepLabel,
            preparationScore: prepScore,
            preparationBlocked: prepBlocked,
            preparationReady: prepReady,
            proposalReady: proposalReady,
            hasContract: hasContract,
            agendaMeeting: agendaMeeting,
            hasVenue: hasVenue,
            activeEventsCount: activeEvents,
            attentionCount: attention,
            criticalRiskHints: criticalHints,
            priorityHints: priorityHints,
            riskHints: riskHints,
            opportunityHints: opportunityHints,
            sources: sources.toSet().toList(),
          ),
          correlationId: sessionId,
          capabilityEnabled: true,
        ),
        at: started,
      );
      if (snapshot != null) {
        recordPanelViews(
          hasPriorities: snapshot.priorities.isNotEmpty,
          hasRisks: snapshot.risks.isNotEmpty,
          hasConflicts: snapshot.conflicts.isNotEmpty,
          hasOpportunities: snapshot.opportunities.isNotEmpty,
          hasRecommendations: snapshot.recommendations.isNotEmpty,
        );
      }
    } else {
      _record(
        started: started,
        tool: tool ?? 'assistant.operationalIntelligence',
      );
    }

    return EventBrainHandoff(
      snapshot: snapshot,
      lifecycleSnapshot: lifecycle,
      dailySnapshot: daily,
      preparationSnapshot: preparation,
      proposalSnapshot: proposal,
      commercialSnapshot: commercial,
      intelligenceHandoff: intelligence,
    );
  }

  String _riskCategory(String title) {
    final t = title.toLowerCase();
    if (t.contains('energia') ||
        t.contains('potência') ||
        t.contains('potencia')) {
      return 'Energia';
    }
    if (t.contains('equipe')) return 'Equipe';
    if (t.contains('cronograma') || t.contains('prazo')) return 'Cronograma';
    if (t.contains('cliente')) return 'Cliente';
    if (t.contains('equipamento')) return 'Equipamentos';
    return 'Geral';
  }

  void _record({DateTime? started, String? tool}) {
    final now = _clock().toUtc();
    _observer.record(
      ExecutiveObservation(
        timestamp: now,
        executiveOpened: _opened,
        summaryViewed: _summary,
        prioritiesViewed: _priorities,
        risksViewed: _risks,
        conflictsViewed: _conflicts,
        opportunitiesViewed: _opportunities,
        recommendationsViewed: _recommendations,
        durationMs: started == null
            ? null
            : now.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
