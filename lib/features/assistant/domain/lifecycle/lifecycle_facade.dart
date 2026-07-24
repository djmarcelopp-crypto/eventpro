import '../commercial/commercial.dart';
import '../intelligence/intelligence.dart';
import '../multimodal/multimodal.dart';
import '../proposal/proposal.dart';
import 'event_health_level.dart';
import 'event_phase_kind.dart';
import 'lifecycle_engine.dart';
import 'lifecycle_observation.dart';
import 'lifecycle_snapshot.dart';

/// Pipeline handoff ending at Event Lifecycle Copilot (read-only).
class LifecycleCopilotHandoff {
  const LifecycleCopilotHandoff({
    required this.snapshot,
    this.proposalSnapshot,
    this.commercialSnapshot,
    this.intelligenceHandoff,
    this.multimodalSnapshot,
  });

  final LifecycleSnapshot? snapshot;
  final ProposalSnapshot? proposalSnapshot;
  final CommercialSnapshot? commercialSnapshot;
  final OperationalIntelligenceHandoff? intelligenceHandoff;
  final MultimodalSnapshot? multimodalSnapshot;

  Map<String, Object?> toDeterministicMap() => {
    'hasSnapshot': snapshot != null,
    'phase': snapshot?.lifecycle.currentPhase.labelPt,
    'health': snapshot?.health.level.labelPt,
    'progress': snapshot?.progress.overallPercent,
    'blockers': snapshot?.blockers.length ?? 0,
    'executes': false,
    'changesPhase': false,
    'movesWorkflow': false,
    'createsTask': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}

/// FEATURE-005 facade — may read upstream copilots; never writes.
class LocalLifecycleFacade {
  LocalLifecycleFacade({
    LocalLifecycleEngine? engine,
    LocalProposalFacade? proposalFacade,
    LocalCommercialFacade? commercialFacade,
    LocalIntelligenceFacade? intelligenceFacade,
    LocalMultimodalFacade? multimodalFacade,
    LifecycleObserver? observer,
    DateTime Function()? clock,
    this.canEventLifecycle = false,
  }) : _engine = engine ?? LocalLifecycleEngine(clock: clock),
       _observer = observer ?? const NoopLifecycleObserver(),
       _clock = clock ?? DateTime.now {
    _proposal = proposalFacade;
    _commercial = commercialFacade;
    _intelligence = intelligenceFacade;
    _multimodal = multimodalFacade;
  }

  final bool canEventLifecycle;
  final LocalLifecycleEngine _engine;
  final LifecycleObserver _observer;
  final DateTime Function() _clock;
  LocalProposalFacade? _proposal;
  LocalCommercialFacade? _commercial;
  LocalIntelligenceFacade? _intelligence;
  LocalMultimodalFacade? _multimodal;

  int _opened = 0;
  int _timeline = 0;
  int _health = 0;
  int _blockers = 0;
  int _nextAction = 0;
  int _summaries = 0;

  LocalLifecycleEngine get engine => _engine;

  void markOpened() {
    _opened++;
    _record(tool: 'ui.lifecycleOpened');
  }

  void markTimelineViewed() {
    _timeline++;
    _record(tool: 'ui.timelineViewed');
  }

  void markHealthViewed() {
    _health++;
    _record(tool: 'ui.healthViewed');
  }

  void markBlockersViewed() {
    _blockers++;
    _record(tool: 'ui.blockersViewed');
  }

  void markNextActionViewed() {
    _nextAction++;
    _record(tool: 'ui.nextActionViewed');
  }

  LifecycleCopilotHandoff analyze({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
    bool enrichFromUpstream = true,
  }) {
    final started = _clock().toUtc();
    final fields = Map<String, Object?>.from(proposedFields);

    ProposalSnapshot? proposal;
    CommercialSnapshot? commercial;
    OperationalIntelligenceHandoff? intel;
    MultimodalSnapshot? multimodal;
    int? commercialPercent;
    int? operationalPercent;
    int? proposalPercent;
    int? checklistPercent;

    if (enrichFromUpstream) {
      try {
        final pFacade =
            _proposal ??
            LocalProposalFacade(clock: _clock, canProposalCopilot: true);
        final ph = pFacade.analyze(
          sourceText: sourceText,
          proposedFields: fields,
          sessionId: sessionId,
          tool: tool ?? 'assistant.commercialSummary',
          enrichFromUpstream: true,
        );
        proposal = ph.snapshot;
        commercial = ph.commercialSnapshot;
        intel = ph.intelligenceHandoff;
        multimodal = ph.multimodalSnapshot;
        if (proposal != null) {
          proposalPercent = proposal.readiness.score;
          final confirmed = proposal.checklist.confirmedCount;
          final total = proposal.checklist.items.length;
          checklistPercent = total == 0
              ? null
              : ((confirmed / total) * 100).round();
          final ctx = proposal.context;
          fields.putIfAbsent('client', () => ctx.client);
          fields.putIfAbsent('event', () => ctx.event);
          fields.putIfAbsent('venue', () => ctx.venue);
          fields.putIfAbsent('date', () => ctx.date);
          fields.putIfAbsent('time', () => ctx.time);
          fields.putIfAbsent('power', () => ctx.power);
          fields.putIfAbsent('team', () => ctx.team);
          fields.putIfAbsent('equipment', () => ctx.equipment);
          fields.putIfAbsent('owner', () => ctx.owner);
          fields.putIfAbsent('setup', () => ctx.setup);
        }
        if (commercial != null) {
          final missing = commercial.context.missingFieldCount;
          commercialPercent = ((8 - missing).clamp(0, 8) / 8 * 100).round();
        }
      } catch (_) {}

      if (_commercial != null && commercial == null) {
        try {
          commercial = _commercial!
              .runPipeline(
                sourceText: sourceText,
                proposedFields: fields,
                sessionId: sessionId,
              )
              .snapshot;
        } catch (_) {}
      }
      if (_intelligence != null && intel == null) {
        try {
          intel = _intelligence!.runPipeline(
            sourceText: sourceText,
            proposedFields: fields,
            sessionId: sessionId,
          );
        } catch (_) {}
      }
      if (intel?.intelligence != null) {
        final pending = intel!.intelligence!.state.pendingActions;
        operationalPercent = (100 - (pending * 10)).clamp(0, 100).toInt();
      }
      if (_multimodal != null && multimodal == null) {
        try {
          multimodal = _multimodal!
              .analyze(inputs: const [], tool: tool)
              .snapshot;
        } catch (_) {}
      }
    }

    LifecycleSnapshot? snapshot;
    if (canEventLifecycle) {
      snapshot = _engine.buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: sourceText,
          proposedFields: fields,
          commercialPercent: commercialPercent,
          operationalPercent: operationalPercent,
          proposalPercent: proposalPercent,
          checklistPercent: checklistPercent,
          correlationId: sessionId,
          sessionId: sessionId,
          capabilityEnabled: true,
        ),
        at: started,
      );
      if (snapshot != null) _summaries++;
    }

    _record(
      started: started,
      tool: tool ?? 'assistant.operationalIntelligence',
    );
    return LifecycleCopilotHandoff(
      snapshot: snapshot,
      proposalSnapshot: proposal,
      commercialSnapshot: commercial,
      intelligenceHandoff: intel,
      multimodalSnapshot: multimodal,
    );
  }

  void _record({DateTime? started, String? tool}) {
    final now = _clock().toUtc();
    _observer.record(
      LifecycleObservation(
        timestamp: now,
        lifecycleOpened: _opened,
        timelineViewed: _timeline,
        healthViewed: _health,
        blockersViewed: _blockers,
        nextActionViewed: _nextAction,
        summaryGenerated: _summaries,
        durationMs: started == null
            ? null
            : now.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
