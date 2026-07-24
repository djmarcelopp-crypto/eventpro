import '../timeline/timeline.dart';
import 'assistant_session.dart';
import 'session_engine.dart';
import 'session_manager.dart';
import 'session_observation.dart';
import 'session_snapshot.dart';
import 'session_state.dart';
import 'session_summary.dart';

/// Pipeline handoff anchored on an operational session.
class OperationalSessionHandoff {
  const OperationalSessionHandoff({
    required this.session,
    required this.timelineHandoff,
    this.snapshot,
  });

  final AssistantSession session;
  final OperationalTimelineHandoff timelineHandoff;
  final SessionSnapshot? snapshot;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': session.sessionId,
    'state': session.state.labelPt,
    'workflowId': session.workflowId,
    'correlationId': session.correlationId,
    'timelineEntries': session.timelineEntries.length,
    'executes': false,
    'persists': false,
    'replacesWorkflow': false,
  };
}

/// CP-10 — Conversation → Session → Context → Workflow → Timeline → …
///
/// Organizes active operational state only. Never executes / never persists.
class LocalSessionFacade {
  LocalSessionFacade({
    LocalSessionEngine? engine,
    LocalSessionManager? manager,
    LocalTimelineFacade? timelineFacade,
    SessionObserver? observer,
    DateTime Function()? clock,
    this.canOperationalSessions = false,
  }) : _engine = engine ?? LocalSessionEngine(clock: clock),
       _observer = observer ?? const NoopSessionObserver(),
       _clock = clock ?? DateTime.now {
    _manager = manager ?? LocalSessionManager(engine: _engine);
    _timeline =
        timelineFacade ??
        LocalTimelineFacade(clock: clock, canOperationalTimeline: true);
  }

  final bool canOperationalSessions;
  final LocalSessionEngine _engine;
  late final LocalSessionManager _manager;
  late final LocalTimelineFacade _timeline;
  final SessionObserver _observer;
  final DateTime Function() _clock;

  int _opened = 0;
  int _closed = 0;
  AssistantSession? _last;

  LocalSessionEngine get engine => _engine;
  LocalSessionManager get manager => _manager;
  AssistantSession? get lastSession => _last;

  /// Opens session (when enabled), runs timeline/workflow pipeline, updates state.
  OperationalSessionHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final session = _requireOpen(sessionId: sessionId, at: started);
    final timelineHandoff = _timeline.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.operationalSession',
    );

    final wf = timelineHandoff.workflow;
    final safe = timelineHandoff.workflowHandoff.safeActionHandoff;
    final pending = _engine.pendingFrom([safe.safeAction]);
    final state = _engine.deriveStateFromWorkflow(wf);

    final updated =
        _engine.touch(
          session.sessionId,
          at: started,
          state: state,
          workflowId: wf.id,
          correlationId: timelineHandoff.correlationId,
          activeGoal: safe.decisionHandoff.goal,
          activePlan: safe.plan,
          activeDraftId: safe.draft.id,
          pendingSafeActions: pending,
          timelineEntries: timelineHandoff.entries,
        ) ??
        session;

    final snapshot = canOperationalSessions
        ? _engine.captureSnapshot(
            updated.sessionId,
            context: safe.decisionHandoff.context,
            workflow: wf,
            timelineEntries: timelineHandoff.entries,
            goals: [safe.decisionHandoff.goal],
            plans: [safe.plan],
            drafts: [safe.draft],
            safeActions: [safe.safeAction],
            at: started,
          )
        : null;

    _last = updated;
    _observe(started, tool ?? 'assistant.operationalSession');
    return OperationalSessionHandoff(
      session: updated,
      timelineHandoff: timelineHandoff,
      snapshot: snapshot,
    );
  }

  AssistantSession? openSession({String? sessionId, String? tool}) {
    final started = _clock().toUtc();
    final session = _engine.openSession(
      sessionId: sessionId,
      capabilityEnabled: canOperationalSessions,
      at: started,
    );
    if (session != null) {
      _opened++;
      _last = session;
    }
    _observe(started, tool ?? 'assistant.operationalSession');
    return session;
  }

  AssistantSession? getSession(String sessionId, {String? tool}) {
    final started = _clock().toUtc();
    final session = _engine.getSession(sessionId);
    _observe(started, tool ?? 'assistant.sessionStatus');
    return session;
  }

  SessionSummary sessionSummary({String? sessionId, String? tool}) {
    final started = _clock().toUtc();
    final session = _resolve(sessionId);
    final summary = _engine.summarize(session);
    _observe(started, tool ?? 'assistant.sessionSummary');
    return summary;
  }

  Map<String, Object?> sessionStatus({String? sessionId, String? tool}) {
    final started = _clock().toUtc();
    final session = _resolve(sessionId);
    _observe(started, tool ?? 'assistant.sessionStatus');
    return {
      'sessionId': session.sessionId,
      'state': session.state.labelPt,
      'workflowId': session.workflowId,
      'enabled': canOperationalSessions,
      'executes': false,
      'persists': false,
      'distinctFrom': 'assistant.session',
    };
  }

  AssistantSession? resumeSession({String? sessionId, String? tool}) {
    final started = _clock().toUtc();
    final id = sessionId ?? _last?.sessionId;
    if (id == null) {
      _observe(started, tool ?? 'assistant.resumeSession');
      return null;
    }
    final snap = _engine.lastSnapshot(id);
    final restored = snap != null
        ? _engine.restoreSnapshot(
            snap,
            capabilityEnabled: canOperationalSessions,
            at: started,
          )
        : _engine.touch(id, at: started, state: SessionState.active);
    if (restored != null) _last = restored;
    _observe(started, tool ?? 'assistant.resumeSession');
    return restored;
  }

  AssistantSession? closeSession({String? sessionId, String? tool}) {
    final started = _clock().toUtc();
    final id = sessionId ?? _last?.sessionId;
    if (id == null) {
      _observe(started, tool ?? 'assistant.closeSession');
      return null;
    }
    final closed = _engine.closeSession(
      id,
      endState: SessionState.completed,
      at: started,
    );
    if (closed != null) {
      _closed++;
      _last = closed;
    }
    _observe(started, tool ?? 'assistant.closeSession');
    return closed;
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalSessions,
    'executes': false,
    'persists': false,
    'replacesWorkflow': false,
    'distinctFrom': 'assistant.session',
    'usesExternalAi': false,
  };

  AssistantSession _requireOpen({String? sessionId, required DateTime at}) {
    if (!canOperationalSessions) {
      return AssistantSession(
        sessionId: sessionId ?? 'opsess-disabled',
        startedAt: at,
        lastActivity: at,
        state: SessionState.created,
      );
    }
    final existing = sessionId != null ? _engine.getSession(sessionId) : _last;
    if (existing != null &&
        (existing.state == SessionState.active ||
            existing.state == SessionState.waitingConfirmation ||
            existing.state == SessionState.paused ||
            existing.state == SessionState.created)) {
      return existing;
    }
    final opened = _engine.openSession(
      sessionId: sessionId,
      capabilityEnabled: true,
      at: at,
    )!;
    _opened++;
    _last = opened;
    return opened;
  }

  AssistantSession _resolve(String? sessionId) {
    if (sessionId != null) {
      final found = _engine.getSession(sessionId);
      if (found != null) return found;
    }
    final last = _last;
    if (last != null) return last;
    final at = _clock().toUtc();
    return AssistantSession(
      sessionId: 'opsess-empty',
      startedAt: at,
      lastActivity: at,
      state: SessionState.created,
    );
  }

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      SessionObservation(
        timestamp: ended,
        sessionsOpened: _opened,
        sessionsClosed: _closed,
        activeSessions: _manager.activeCount,
        pausedSessions: _manager.pausedCount,
        expiredSessions: _manager.expiredCount,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
