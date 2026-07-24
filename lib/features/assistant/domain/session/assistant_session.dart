import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../safe_actions/safe_action.dart';
import '../timeline/timeline_entry.dart';
import 'session_state.dart';

/// CP-3 — active operational PLAY session (never persists ERP).
class AssistantSession {
  const AssistantSession({
    required this.sessionId,
    required this.startedAt,
    required this.lastActivity,
    required this.state,
    this.workflowId,
    this.correlationId,
    this.activeGoal,
    this.activePlan,
    this.activeDraftId,
    this.pendingSafeActions = const [],
    this.timelineEntries = const [],
  });

  final String sessionId;
  final String? workflowId;
  final String? correlationId;
  final DateTime startedAt;
  final DateTime lastActivity;
  final SessionState state;
  final Goal? activeGoal;
  final ExecutionPlan? activePlan;
  final String? activeDraftId;
  final List<SafeAction> pendingSafeActions;
  final List<TimelineEntry> timelineEntries;

  Duration get elapsed => lastActivity.difference(startedAt);

  AssistantSession copyWith({
    String? workflowId,
    String? correlationId,
    DateTime? lastActivity,
    SessionState? state,
    Goal? activeGoal,
    ExecutionPlan? activePlan,
    String? activeDraftId,
    List<SafeAction>? pendingSafeActions,
    List<TimelineEntry>? timelineEntries,
    bool clearWorkflow = false,
    bool clearGoal = false,
    bool clearPlan = false,
    bool clearDraft = false,
  }) {
    return AssistantSession(
      sessionId: sessionId,
      workflowId: clearWorkflow ? null : (workflowId ?? this.workflowId),
      correlationId: correlationId ?? this.correlationId,
      startedAt: startedAt,
      lastActivity: lastActivity ?? this.lastActivity,
      state: state ?? this.state,
      activeGoal: clearGoal ? null : (activeGoal ?? this.activeGoal),
      activePlan: clearPlan ? null : (activePlan ?? this.activePlan),
      activeDraftId: clearDraft ? null : (activeDraftId ?? this.activeDraftId),
      pendingSafeActions: pendingSafeActions ?? this.pendingSafeActions,
      timelineEntries: timelineEntries ?? this.timelineEntries,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': sessionId,
    'workflowId': workflowId,
    'correlationId': correlationId,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'lastActivity': lastActivity.toUtc().toIso8601String(),
    'state': state.labelPt,
    'activeGoal': activeGoal?.type.name,
    'activePlan': activePlan?.planId,
    'activeDraft': activeDraftId,
    'pendingSafeActions': pendingSafeActions.map((a) => a.actionId).toList(),
    'timelineEntries': timelineEntries.length,
    'executes': false,
    'persists': false,
  };
}
