import '../commercial/commercial.dart';
import '../intelligence/intelligence.dart';
import '../multimodal/multimodal.dart';
import 'proposal_engine.dart';
import 'proposal_observation.dart';
import 'proposal_snapshot.dart';

/// Pipeline handoff ending at Proposal Copilot (read-only).
class ProposalCopilotHandoff {
  const ProposalCopilotHandoff({
    required this.snapshot,
    this.commercialSnapshot,
    this.intelligenceHandoff,
    this.multimodalSnapshot,
  });

  final ProposalSnapshot? snapshot;
  final CommercialSnapshot? commercialSnapshot;
  final OperationalIntelligenceHandoff? intelligenceHandoff;
  final MultimodalSnapshot? multimodalSnapshot;

  Map<String, Object?> toDeterministicMap() => {
    'hasSnapshot': snapshot != null,
    'readiness': snapshot?.readiness.score,
    'pending': snapshot?.pendingItems.length ?? 0,
    'risks': snapshot?.risks.length ?? 0,
    'opportunities': snapshot?.opportunities.length ?? 0,
    'suggestions': snapshot?.suggestions.length ?? 0,
    'executes': false,
    'persists': false,
    'createsDraft': false,
    'createsQuote': false,
    'createsContract': false,
    'sendsProposal': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}

/// FEATURE-004 facade — may *read* commercial/operational/multimodal; never writes.
class LocalProposalFacade {
  LocalProposalFacade({
    LocalProposalCopilotEngine? engine,
    LocalCommercialFacade? commercialFacade,
    LocalIntelligenceFacade? intelligenceFacade,
    LocalMultimodalFacade? multimodalFacade,
    ProposalObserver? observer,
    DateTime Function()? clock,
    this.canProposalCopilot = false,
  }) : _engine = engine ?? LocalProposalCopilotEngine(clock: clock),
       _observer = observer ?? const NoopProposalObserver(),
       _clock = clock ?? DateTime.now {
    _commercial = commercialFacade;
    _intelligence = intelligenceFacade;
    _multimodal = multimodalFacade;
  }

  final bool canProposalCopilot;
  final LocalProposalCopilotEngine _engine;
  final ProposalObserver _observer;
  final DateTime Function() _clock;
  LocalCommercialFacade? _commercial;
  LocalIntelligenceFacade? _intelligence;
  LocalMultimodalFacade? _multimodal;

  int _opened = 0;
  int _generated = 0;
  int _readiness = 0;
  int _checklists = 0;
  int _suggestions = 0;

  LocalProposalCopilotEngine get engine => _engine;

  void markOpened() {
    _opened++;
    _record(tool: 'ui.proposalOpened');
  }

  void markChecklistViewed() {
    _checklists++;
    _record(tool: 'ui.checklistsViewed');
  }

  void markSuggestionsViewed() {
    _suggestions++;
    _record(tool: 'ui.suggestionsViewed');
  }

  ProposalCopilotHandoff analyze({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
    bool enrichFromUpstream = true,
  }) {
    final started = _clock().toUtc();
    final fields = Map<String, Object?>.from(proposedFields);

    CommercialSnapshot? commercial;
    OperationalIntelligenceHandoff? intel;
    MultimodalSnapshot? multimodal;

    if (enrichFromUpstream) {
      // Read-only enrichment labels — never mutate upstream engines' ERP state.
      try {
        final cFacade =
            _commercial ??
            LocalCommercialFacade(clock: _clock, canCommercialCopilot: true);
        final handoff = cFacade.runPipeline(
          sourceText: sourceText,
          proposedFields: fields,
          sessionId: sessionId,
          tool: tool ?? 'assistant.commercialSummary',
        );
        commercial = handoff.snapshot;
        intel = handoff.intelligenceHandoff;
        final ctx = commercial?.context;
        if (ctx != null) {
          fields.putIfAbsent('client', () => ctx.client);
          fields.putIfAbsent('event', () => ctx.event);
          fields.putIfAbsent('venue', () => ctx.venue);
          fields.putIfAbsent('date', () => ctx.date);
          fields.putIfAbsent('time', () => ctx.time);
          fields.putIfAbsent('audience', () => ctx.audience);
          fields.putIfAbsent('owner', () => ctx.owner);
          fields.putIfAbsent('notes', () => ctx.notes);
        }
      } catch (_) {
        // Isolation: proposal engine still runs without upstream.
      }

      if (_intelligence != null) {
        try {
          intel ??= _intelligence!.runPipeline(
            sourceText: sourceText,
            proposedFields: fields,
            sessionId: sessionId,
            tool: tool ?? 'assistant.operationalIntelligence',
          );
        } catch (_) {}
      }

      if (_multimodal != null) {
        try {
          multimodal = _multimodal!
              .analyze(
                inputs: const [],
                tool: tool ?? 'assistant.multimodalSummary',
              )
              .snapshot;
        } catch (_) {}
      }
    }

    ProposalSnapshot? snapshot;
    if (canProposalCopilot) {
      snapshot = _engine.buildSnapshot(
        ProposalAnalyzeInput(
          sourceText: sourceText,
          proposedFields: fields,
          correlationId: sessionId,
          sessionId: sessionId,
          capabilityEnabled: true,
        ),
        at: started,
      );
      if (snapshot != null) {
        _generated++;
        _readiness++;
      }
    }

    _record(started: started, tool: tool ?? 'assistant.commercialSummary');

    return ProposalCopilotHandoff(
      snapshot: snapshot,
      commercialSnapshot: commercial,
      intelligenceHandoff: intel,
      multimodalSnapshot: multimodal,
    );
  }

  void _record({DateTime? started, String? tool}) {
    final now = _clock().toUtc();
    _observer.record(
      ProposalObservation(
        timestamp: now,
        proposalOpened: _opened,
        proposalGenerated: _generated,
        readinessCalculated: _readiness,
        checklistsViewed: _checklists,
        suggestionsViewed: _suggestions,
        durationMs: started == null
            ? null
            : now.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
