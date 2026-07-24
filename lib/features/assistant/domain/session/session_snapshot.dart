import '../context/conversation_context.dart';
import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../safe_actions/safe_action.dart';
import '../timeline/timeline_entry.dart';
import '../workflows/workflow.dart';
import 'assistant_session.dart';
import 'session_state.dart';

/// CP-5 — consistent in-memory snapshot of an operational session.
class SessionSnapshot {
  const SessionSnapshot({
    required this.session,
    required this.capturedAt,
    this.context,
    this.workflow,
    this.timelineEntries = const [],
    this.goals = const [],
    this.plans = const [],
    this.drafts = const [],
    this.safeActions = const [],
  });

  final AssistantSession session;
  final DateTime capturedAt;
  final ConversationContext? context;
  final OperationalWorkflow? workflow;
  final List<TimelineEntry> timelineEntries;
  final List<Goal> goals;
  final List<ExecutionPlan> plans;
  final List<DraftAction> drafts;
  final List<SafeAction> safeActions;

  String get sessionId => session.sessionId;
  SessionState get state => session.state;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': sessionId,
    'state': state.labelPt,
    'capturedAt': capturedAt.toUtc().toIso8601String(),
    'hasContext': context != null,
    'workflowId': workflow?.id ?? session.workflowId,
    'timelineEntries': timelineEntries.length,
    'goals': goals.map((g) => g.id).toList(),
    'plans': plans.map((p) => p.planId).toList(),
    'drafts': drafts.map((d) => d.id).toList(),
    'safeActions': safeActions.map((a) => a.actionId).toList(),
    'executes': false,
    'persists': false,
  };
}
