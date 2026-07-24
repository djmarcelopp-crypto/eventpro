import '../lifecycle/lifecycle.dart';
import '../proposal/proposal.dart';
import 'daily_event_ref.dart';
import 'daily_operation_snapshot.dart';
import 'daily_operations_engine.dart';
import 'daily_operations_observation.dart';

/// Pipeline handoff ending at Daily Operations Copilot (read-only).
class DailyOperationsHandoff {
  const DailyOperationsHandoff({
    required this.snapshot,
    this.lifecycleSnapshot,
    this.proposalSnapshot,
  });

  final DailyOperationSnapshot? snapshot;
  final LifecycleSnapshot? lifecycleSnapshot;
  final ProposalSnapshot? proposalSnapshot;

  Map<String, Object?> toDeterministicMap() => {
    'hasSnapshot': snapshot != null,
    'eventsToday': snapshot?.eventsToday.length ?? 0,
    'alerts': snapshot?.alerts.length ?? 0,
    'priorities': snapshot?.priorities.length ?? 0,
    'executes': false,
    'createsTask': false,
    'sendsMessage': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}

/// FEATURE-006 facade — may read lifecycle/proposal; never writes.
class LocalDailyOperationsFacade {
  LocalDailyOperationsFacade({
    LocalDailyOperationsEngine? engine,
    LocalLifecycleFacade? lifecycleFacade,
    LocalProposalFacade? proposalFacade,
    DailyOperationsObserver? observer,
    DateTime Function()? clock,
    this.canDailyOperations = false,
  }) : _engine = engine ?? LocalDailyOperationsEngine(clock: clock),
       _observer = observer ?? const NoopDailyOperationsObserver(),
       _clock = clock ?? DateTime.now {
    _lifecycle = lifecycleFacade;
    _proposal = proposalFacade;
  }

  final bool canDailyOperations;
  final LocalDailyOperationsEngine _engine;
  final DailyOperationsObserver _observer;
  final DateTime Function() _clock;
  LocalLifecycleFacade? _lifecycle;
  LocalProposalFacade? _proposal;

  int _opened = 0;
  int _summary = 0;
  int _alerts = 0;
  int _priorities = 0;

  LocalDailyOperationsEngine get engine => _engine;

  void markOpened() {
    _opened++;
    _record(tool: 'ui.dailyOpened');
  }

  void markSummaryViewed() {
    _summary++;
    _record(tool: 'ui.dailySummaryViewed');
  }

  void markAlertsViewed() {
    _alerts++;
    _record(tool: 'ui.alertsViewed');
  }

  void markPrioritiesViewed() {
    _priorities++;
    _record(tool: 'ui.prioritiesViewed');
  }

  DailyOperationsHandoff analyze({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    List<DailyEventRef> eventsToday = const [],
    List<DailyEventRef> eventsThisWeek = const [],
    String? sessionId,
    String? tool,
    bool enrichFromUpstream = true,
  }) {
    final started = _clock().toUtc();
    final fields = Map<String, Object?>.from(proposedFields);
    var today = List<DailyEventRef>.from(eventsToday);
    var week = List<DailyEventRef>.from(eventsThisWeek);

    LifecycleSnapshot? lifecycle;
    ProposalSnapshot? proposal;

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
        if (lifecycle != null) {
          final title =
              lifecycle.lifecycle.event ??
              fields['event']?.toString() ??
              fields['evento']?.toString();
          if (title != null && title.trim().isNotEmpty) {
            final ref = DailyEventRef(
              id: lifecycle.lifecycle.id,
              title: title.trim(),
              statusLabel: lifecycle.lifecycle.currentPhase.labelPt,
              needsAttention:
                  lifecycle.blockers.isNotEmpty ||
                  lifecycle.health.level.labelPt == 'WARNING' ||
                  lifecycle.health.level.labelPt == 'CRITICAL',
              hasCriticalRisk: lifecycle.health.level.labelPt == 'CRITICAL',
            );
            if (!today.any((e) => e.title == ref.title)) today.add(ref);
            if (!week.any((e) => e.title == ref.title)) week.add(ref);
          }
          if (lifecycle.blockers.any((b) => b.id == 'block-power')) {
            fields['energiaPendente'] = true;
          }
          if (lifecycle.blockers.any((b) => b.id == 'block-team')) {
            fields['equipePendente'] = true;
          }
        }
        if (proposal != null) {
          fields.putIfAbsent('client', () => proposal!.context.client);
          fields.putIfAbsent('event', () => proposal!.context.event);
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
    }

    DailyOperationSnapshot? snapshot;
    if (canDailyOperations) {
      snapshot = _engine.buildSnapshot(
        DailyOperationsAnalyzeInput(
          sourceText: sourceText,
          proposedFields: fields,
          eventsToday: today,
          eventsThisWeek: week,
          correlationId: sessionId,
          capabilityEnabled: true,
        ),
        at: started,
      );
      if (snapshot != null) _summary++;
    }

    _record(
      started: started,
      tool: tool ?? 'assistant.operationalIntelligence',
    );
    return DailyOperationsHandoff(
      snapshot: snapshot,
      lifecycleSnapshot: lifecycle,
      proposalSnapshot: proposal,
    );
  }

  void _record({DateTime? started, String? tool}) {
    final now = _clock().toUtc();
    _observer.record(
      DailyOperationsObservation(
        timestamp: now,
        dailyOpened: _opened,
        dailySummaryViewed: _summary,
        alertsViewed: _alerts,
        prioritiesViewed: _priorities,
        durationMs: started == null
            ? null
            : now.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
