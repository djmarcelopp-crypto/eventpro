import '../context/conversation_context.dart';
import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../safe_actions/safe_action.dart';
import '../safe_actions/safe_action_status.dart';
import '../timeline/timeline_entry.dart';
import '../workflows/workflow.dart';
import '../workflows/workflow_state.dart';
import 'assistant_session.dart';
import 'session_snapshot.dart';
import 'session_state.dart';
import 'session_summary.dart';

/// CP-2 — in-memory operational session engine (never executes / never persists).
abstract class SessionEngine {
  AssistantSession? openSession({
    String? sessionId,
    bool capabilityEnabled = false,
    DateTime? at,
  });

  AssistantSession? getSession(String sessionId);

  AssistantSession? closeSession(
    String sessionId, {
    SessionState endState = SessionState.completed,
    DateTime? at,
  });

  AssistantSession? restoreSnapshot(
    SessionSnapshot snapshot, {
    bool capabilityEnabled = false,
    DateTime? at,
  });

  SessionSnapshot? captureSnapshot(
    String sessionId, {
    ConversationContext? context,
    OperationalWorkflow? workflow,
    List<TimelineEntry> timelineEntries = const [],
    List<Goal> goals = const [],
    List<ExecutionPlan> plans = const [],
    List<DraftAction> drafts = const [],
    List<SafeAction> safeActions = const [],
    DateTime? at,
  });

  SessionSummary summarize(AssistantSession session);
}

class LocalSessionEngine implements SessionEngine {
  LocalSessionEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, AssistantSession> _sessions = {};
  final Map<String, SessionSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, AssistantSession> get sessions => Map.unmodifiable(_sessions);

  @override
  AssistantSession? openSession({
    String? sessionId,
    bool capabilityEnabled = false,
    DateTime? at,
  }) {
    if (!capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    _seq++;
    final id = sessionId ?? 'opsess-$_seq-${now.millisecondsSinceEpoch}';
    final session = AssistantSession(
      sessionId: id,
      startedAt: now,
      lastActivity: now,
      state: SessionState.active,
    );
    _sessions[id] = session;
    return session;
  }

  @override
  AssistantSession? getSession(String sessionId) => _sessions[sessionId];

  @override
  AssistantSession? closeSession(
    String sessionId, {
    SessionState endState = SessionState.completed,
    DateTime? at,
  }) {
    final current = _sessions[sessionId];
    if (current == null) return null;
    final now = (at ?? _clock()).toUtc();
    final closed = current.copyWith(state: endState, lastActivity: now);
    _sessions[sessionId] = closed;
    return closed;
  }

  @override
  AssistantSession? restoreSnapshot(
    SessionSnapshot snapshot, {
    bool capabilityEnabled = false,
    DateTime? at,
  }) {
    if (!capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final restored = snapshot.session.copyWith(
      state: SessionState.active,
      lastActivity: now,
    );
    _sessions[restored.sessionId] = restored;
    _snapshots[restored.sessionId] = snapshot;
    return restored;
  }

  @override
  SessionSnapshot? captureSnapshot(
    String sessionId, {
    ConversationContext? context,
    OperationalWorkflow? workflow,
    List<TimelineEntry> timelineEntries = const [],
    List<Goal> goals = const [],
    List<ExecutionPlan> plans = const [],
    List<DraftAction> drafts = const [],
    List<SafeAction> safeActions = const [],
    DateTime? at,
  }) {
    final session = _sessions[sessionId];
    if (session == null) return null;
    final now = (at ?? _clock()).toUtc();
    final snap = SessionSnapshot(
      session: session,
      capturedAt: now,
      context: context,
      workflow: workflow,
      timelineEntries: List.unmodifiable(timelineEntries),
      goals: List.unmodifiable(goals),
      plans: List.unmodifiable(plans),
      drafts: List.unmodifiable(drafts),
      safeActions: List.unmodifiable(safeActions),
    );
    _snapshots[sessionId] = snap;
    return snap;
  }

  SessionSnapshot? lastSnapshot(String sessionId) => _snapshots[sessionId];

  AssistantSession? touch(
    String sessionId, {
    required DateTime at,
    SessionState? state,
    String? workflowId,
    String? correlationId,
    Goal? activeGoal,
    ExecutionPlan? activePlan,
    String? activeDraftId,
    List<SafeAction>? pendingSafeActions,
    List<TimelineEntry>? timelineEntries,
  }) {
    final current = _sessions[sessionId];
    if (current == null) return null;
    final updated = current.copyWith(
      lastActivity: at,
      state: state,
      workflowId: workflowId,
      correlationId: correlationId,
      activeGoal: activeGoal,
      activePlan: activePlan,
      activeDraftId: activeDraftId,
      pendingSafeActions: pendingSafeActions,
      timelineEntries: timelineEntries,
    );
    _sessions[sessionId] = updated;
    return updated;
  }

  @override
  SessionSummary summarize(AssistantSession session) {
    final duration = session.elapsed;
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    final durationLabel = minutes > 0
        ? '${minutes}m ${seconds}s'
        : '${duration.inSeconds}s';

    final pending = <String>[
      ...session.pendingSafeActions.map((a) => a.actionId),
    ];
    if (session.activeDraftId != null) {
      pending.add('draft:${session.activeDraftId}');
    }

    String nextStep = 'Nenhuma';
    if (session.state == SessionState.waitingConfirmation) {
      nextStep = 'Confirmação de Safe Action';
    } else if (session.activeDraftId != null) {
      nextStep = 'Validar Draft';
    } else if (session.activePlan != null) {
      nextStep = 'Seguir plano ${session.activePlan!.planId}';
    } else if (session.state == SessionState.active) {
      nextStep = 'Continuar conversa';
    }

    return SessionSummary(
      sessionDurationLabel: durationLabel,
      currentWorkflowLabel: session.workflowId ?? 'Nenhum',
      lastActivityLabel: session.lastActivity.toUtc().toIso8601String(),
      pendingItems: pending,
      nextStepLabel: nextStep,
      eventCount: session.timelineEntries.length,
      sessionId: session.sessionId,
      stateLabel: session.state.labelPt,
    );
  }

  SessionState deriveStateFromWorkflow(OperationalWorkflow? workflow) {
    if (workflow == null) return SessionState.active;
    return switch (workflow.state) {
      OperationalWorkflowState.waitingConfirmation =>
        SessionState.waitingConfirmation,
      OperationalWorkflowState.completed => SessionState.completed,
      OperationalWorkflowState.cancelled => SessionState.cancelled,
      OperationalWorkflowState.blocked => SessionState.paused,
      OperationalWorkflowState.created => SessionState.created,
      OperationalWorkflowState.inProgress => SessionState.active,
    };
  }

  List<SafeAction> pendingFrom(List<SafeAction> actions) => actions
      .where(
        (a) =>
            a.status == SafeActionRequestStatus.waitingConfirmation ||
            a.status == SafeActionRequestStatus.readyForExecution,
      )
      .toList();
}
