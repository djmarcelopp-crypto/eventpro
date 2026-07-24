import '../commercial/commercial.dart';
import '../daily_operations/daily_operations.dart';
import '../intelligence/intelligence.dart';
import '../lifecycle/lifecycle.dart';
import '../proposal/proposal.dart';
import '../timeline/timeline.dart';
import '../workflows/workflows.dart';
import 'preparation_engine.dart';
import 'preparation_observation.dart';
import 'preparation_snapshot.dart';

/// Pipeline handoff ending at Event Preparation Copilot (read-only).
class PreparationHandoff {
  const PreparationHandoff({
    required this.snapshot,
    this.lifecycleSnapshot,
    this.dailySnapshot,
    this.proposalSnapshot,
    this.commercialSnapshot,
    this.intelligenceHandoff,
  });

  final PreparationSnapshot? snapshot;
  final LifecycleSnapshot? lifecycleSnapshot;
  final DailyOperationSnapshot? dailySnapshot;
  final ProposalSnapshot? proposalSnapshot;
  final CommercialSnapshot? commercialSnapshot;
  final OperationalIntelligenceHandoff? intelligenceHandoff;

  Map<String, Object?> toDeterministicMap() => {
    'hasSnapshot': snapshot != null,
    'readiness': snapshot?.readiness.scorePercent ?? 0,
    'issues': snapshot?.issues.length ?? 0,
    'recommendations': snapshot?.recommendations.length ?? 0,
    'executes': false,
    'altersChecklist': false,
    'changesPhase': false,
    'approvesEvent': false,
    'createsTask': false,
    'movesWorkflow': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}

/// FEATURE-008 facade — may read upstream copilots; never writes.
class LocalPreparationFacade {
  LocalPreparationFacade({
    LocalPreparationEngine? engine,
    LocalLifecycleFacade? lifecycleFacade,
    LocalDailyOperationsFacade? dailyFacade,
    LocalProposalFacade? proposalFacade,
    LocalCommercialFacade? commercialFacade,
    LocalIntelligenceFacade? intelligenceFacade,
    LocalWorkflowFacade? workflowFacade,
    LocalTimelineFacade? timelineFacade,
    PreparationObserver? observer,
    DateTime Function()? clock,
    this.canEventPreparation = false,
  }) : _engine = engine ?? LocalPreparationEngine(clock: clock),
       _observer = observer ?? const NoopPreparationObserver(),
       _clock = clock ?? DateTime.now {
    _lifecycle = lifecycleFacade;
    _daily = dailyFacade;
    _proposal = proposalFacade;
    _commercial = commercialFacade;
    _intelligence = intelligenceFacade;
    _workflow = workflowFacade;
    _timeline = timelineFacade;
  }

  final bool canEventPreparation;
  final LocalPreparationEngine _engine;
  final PreparationObserver _observer;
  final DateTime Function() _clock;
  LocalLifecycleFacade? _lifecycle;
  LocalDailyOperationsFacade? _daily;
  LocalProposalFacade? _proposal;
  LocalCommercialFacade? _commercial;
  LocalIntelligenceFacade? _intelligence;
  LocalWorkflowFacade? _workflow;
  LocalTimelineFacade? _timeline;

  int _opened = 0;
  int _readiness = 0;
  int _issues = 0;
  int _recommendations = 0;

  LocalPreparationEngine get engine => _engine;

  void markOpened() {
    _opened++;
    _record(tool: 'ui.preparationOpened');
  }

  void markReadinessViewed() {
    _readiness++;
    _record(tool: 'ui.readinessViewed');
  }

  void markIssuesViewed() {
    _issues++;
    _record(tool: 'ui.issuesViewed');
  }

  void markRecommendationsViewed() {
    _recommendations++;
    _record(tool: 'ui.recommendationsViewed');
  }

  /// Record counters for a completed Ready Check view (integrated PLAY path).
  void recordPanelViews({
    required bool hasIssues,
    required bool hasRecommendations,
  }) {
    _opened++;
    _readiness++;
    if (hasIssues) _issues++;
    if (hasRecommendations) _recommendations++;
    _record(tool: 'ui.preparationPanel');
  }

  PreparationHandoff analyze({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
    bool enrichFromUpstream = true,
  }) {
    final started = _clock().toUtc();
    final fields = Map<String, Object?>.from(proposedFields);

    LifecycleSnapshot? lifecycle;
    DailyOperationSnapshot? daily;
    ProposalSnapshot? proposal;
    CommercialSnapshot? commercial;
    OperationalIntelligenceHandoff? intelligence;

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
        proposal = lh.proposalSnapshot;
        commercial = lh.commercialSnapshot;
        intelligence = lh.intelligenceHandoff;
        if (lifecycle != null) {
          fields.putIfAbsent(
            'evento',
            () => lifecycle!.lifecycle.event ?? fields['event'],
          );
          // Never invent blockers against explicit positive evidence in the turn.
          final lower = sourceText.toLowerCase();
          bool affirmed(List<String> phrases, List<String> keys) {
            for (final k in keys) {
              if (fields[k] == true) return true;
            }
            for (final p in phrases) {
              if (lower.contains(p)) return true;
            }
            return false;
          }

          if (lifecycle.blockers.any((b) => b.id == 'block-power') &&
              !affirmed(
                const ['energia confirmada', 'potência ok', 'potencia ok'],
                const ['energiaConfirmada', 'powerReady'],
              )) {
            fields['energiaPendente'] = true;
          }
          if (lifecycle.blockers.any((b) => b.id == 'block-team') &&
              !affirmed(
                const ['equipe confirmada', 'equipe completa', 'equipe ok'],
                const ['equipeConfirmada', 'teamReady'],
              )) {
            fields['equipePendente'] = true;
          }
          if (lifecycle.blockers.any(
                (b) => b.title.toLowerCase().contains('local'),
              ) &&
              !affirmed(
                const ['local confirmado', 'venue ok', 'local pronto'],
                const ['localConfirmado', 'venueReady'],
              )) {
            fields['localPendente'] = true;
          }
          if (lifecycle.health.level.labelPt == 'CRITICAL') {
            fields.putIfAbsent('critical', () => true);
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
          final lower = sourceText.toLowerCase();
          for (final a in daily.alerts) {
            final t = a.title.toLowerCase();
            if (t.contains('energia') &&
                !lower.contains('energia confirmada') &&
                fields['energiaConfirmada'] != true) {
              fields['energiaPendente'] = true;
            }
            if (t.contains('equipe') &&
                !lower.contains('equipe confirmada') &&
                !lower.contains('equipe completa') &&
                fields['equipeConfirmada'] != true) {
              fields['equipePendente'] = true;
            }
            if (t.contains('equipamento') &&
                !lower.contains('equipamentos ok') &&
                !lower.contains('equipamento confirmado') &&
                fields['equipamentoConfirmado'] != true) {
              fields['equipamentoPendente'] = true;
            }
            if (t.contains('cronograma') &&
                !lower.contains('cronograma ok') &&
                fields['cronogramaOk'] != true) {
              fields['cronogramaApertado'] = true;
            }
            if (t.contains('cliente') &&
                !lower.contains('cliente ok') &&
                !lower.contains('cliente alinhado') &&
                fields['clienteOk'] != true) {
              fields['clienteAguardando'] = true;
            }
          }
        }
      } catch (_) {}

      if (_proposal != null && proposal == null) {
        try {
          proposal = _proposal!
              .analyze(
                sourceText: sourceText,
                proposedFields: fields,
                sessionId: sessionId,
                enrichFromUpstream: false,
              )
              .snapshot;
        } catch (_) {}
      }

      if (_commercial != null && commercial == null) {
        try {
          commercial = _commercial!
              .runPipeline(
                sourceText: sourceText,
                proposedFields: fields,
                sessionId: sessionId,
                tool: tool,
              )
              .snapshot;
        } catch (_) {}
      }

      if (_intelligence != null && intelligence == null) {
        try {
          intelligence = _intelligence!.runPipeline(
            sourceText: sourceText,
            proposedFields: fields,
            sessionId: sessionId,
            tool: tool,
          );
        } catch (_) {}
      }

      // Optional workflow/timeline read — never mutate; ignore failures.
      try {
        _workflow?.runPipeline(
          sourceText: sourceText,
          proposedFields: fields,
          tool: tool ?? 'assistant.operationalIntelligence',
        );
      } catch (_) {}
      try {
        _timeline?.runPipeline(
          sourceText: sourceText,
          proposedFields: fields,
          tool: tool ?? 'assistant.operationalIntelligence',
        );
      } catch (_) {}
    }

    PreparationSnapshot? snapshot;
    if (canEventPreparation) {
      snapshot = _engine.buildSnapshot(
        PreparationAnalyzeInput(
          sourceText: sourceText,
          proposedFields: fields,
          correlationId: sessionId,
          capabilityEnabled: true,
        ),
        at: started,
      );
      if (snapshot != null) {
        recordPanelViews(
          hasIssues: snapshot.issues.isNotEmpty,
          hasRecommendations: snapshot.recommendations.isNotEmpty,
        );
      }
    } else {
      _record(
        started: started,
        tool: tool ?? 'assistant.operationalIntelligence',
      );
    }

    return PreparationHandoff(
      snapshot: snapshot,
      lifecycleSnapshot: lifecycle,
      dailySnapshot: daily,
      proposalSnapshot: proposal,
      commercialSnapshot: commercial,
      intelligenceHandoff: intelligence,
    );
  }

  void _record({DateTime? started, String? tool}) {
    final now = _clock().toUtc();
    _observer.record(
      PreparationObservation(
        timestamp: now,
        preparationOpened: _opened,
        readinessViewed: _readiness,
        issuesViewed: _issues,
        recommendationsViewed: _recommendations,
        durationMs: started == null
            ? null
            : now.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
