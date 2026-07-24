import '../drafts/draft_action.dart';
import '../drafts/draft_types.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../planning/goal_type.dart';
import '../planning/plan_status.dart';
import '../planning/planning_facade.dart';
import 'context_engine.dart';
import 'context_observation.dart';
import 'context_snapshot.dart';
import 'context_status.dart';
import 'context_summary.dart';
import 'conversation_context.dart';

/// Result of Context → Planner → Draft flow (never executes / never persists).
class ContextPlanningHandoff {
  const ContextPlanningHandoff({
    required this.context,
    required this.goal,
    required this.plan,
    required this.draft,
    required this.snapshot,
  });

  final ConversationContext context;
  final Goal goal;
  final ExecutionPlan plan;
  final DraftAction draft;
  final ContextSnapshot snapshot;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': context.sessionId,
    'goalId': goal.id,
    'planId': plan.planId,
    'draftId': draft.id,
    'status': context.status.labelPt,
    'persists': false,
    'executes': false,
    'next': 'Preview → Validation → Confirmation → Safe Action',
  };
}

/// CP-6 — facade integrating Context Engine with Planning / Draft (session only).
class LocalContextFacade {
  LocalContextFacade({
    ConversationContextEngine? engine,
    LocalPlanningFacade? planning,
    ContextObserver? observer,
    DateTime Function()? clock,
    this.canConversationContext = false,
    String? sessionId,
  }) : _engine =
           engine ??
           LocalConversationContextEngine(sessionId: sessionId, clock: clock),
       _planning =
           planning ??
           LocalPlanningFacade(
             clock: clock,
             canExecutionPlanning: true,
             canCreateDraftActions: true,
           ),
       _observer = observer ?? const NoopContextObserver(),
       _clock = clock ?? DateTime.now;

  final bool canConversationContext;
  final ConversationContextEngine _engine;
  final LocalPlanningFacade _planning;
  final ContextObserver _observer;
  final DateTime Function() _clock;

  ConversationContext get current => _engine.current;

  ContextSnapshot context({String? tool}) {
    final started = _clock().toUtc();
    final snap = _engine.snapshot(at: started);
    _observe(snap, started, tool ?? 'assistant.workingContext');
    return snap;
  }

  ContextSnapshot resume({String? tool}) {
    final started = _clock().toUtc();
    final snap = _engine.snapshot(at: started);
    _observe(snap, started, tool ?? 'assistant.resume');
    return snap;
  }

  ContextSummary summary({String? tool}) {
    final started = _clock().toUtc();
    final sum = _engine.summarize();
    _observe(
      _engine.snapshot(at: started),
      started,
      tool ?? 'assistant.contextSummary',
    );
    return sum;
  }

  List<String> pending({String? tool}) {
    final started = _clock().toUtc();
    final items = _engine.current.pendingItems;
    _observe(
      _engine.snapshot(at: started),
      started,
      tool ?? 'assistant.pending',
    );
    return List.unmodifiable(items);
  }

  ConversationContext clearContext({String? tool}) {
    final started = _clock().toUtc();
    final cleared = _engine.clear(at: started);
    _observe(
      _engine.snapshot(at: started),
      started,
      tool ?? 'assistant.clearContext',
    );
    return cleared;
  }

  /// Conversation → Context → Goal → Plan → Draft (organization only).
  ContextPlanningHandoff runOperationalFlow({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    PlanningInputChannel channel = PlanningInputChannel.chat,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final plan = _planning.planFromConversation(
      sourceText: sourceText,
      channel: channel,
    );
    final goal =
        _planning.getGoal(plan.goalId ?? '') ??
        Goal(
          id: plan.goalId ?? 'goal-orphan',
          type: plan.goalType,
          title: plan.goalType.labelPt,
          channel: channel,
          createdAt: started,
          sourceText: sourceText,
        );
    _engine.rememberGoal(goal, at: started);
    _engine.rememberPlan(plan, at: started);

    final handoff = _planning.buildDraftFromPlan(
      planId: plan.planId,
      proposedFields: proposedFields,
    );
    final draft = handoff.draft;
    _engine.rememberDraft(draft, at: started);
    final snap = _engine.snapshot(at: started);
    _observe(snap, started, tool ?? 'assistant.workingContext');
    return ContextPlanningHandoff(
      context: _engine.current,
      goal: goal,
      plan: plan,
      draft: draft,
      snapshot: snap,
    );
  }

  ConversationContext markDraftAwaitingConfirmation(DraftAction draft) {
    final started = _clock().toUtc();
    final updated = draft.copyWith(status: DraftStatus.awaitingConfirmation);
    _engine.rememberDraft(updated, at: started);
    _engine.markWaitingConfirmation(at: started);
    _observe(
      _engine.snapshot(at: started),
      started,
      'assistant.workingContext',
    );
    return _engine.current;
  }

  Map<String, Object?> statusMap() => {
    'enabled': canConversationContext,
    'persists': false,
    'executes': false,
    'usesExternalAi': false,
  };

  void _observe(ContextSnapshot snap, DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      ContextObservation(
        timestamp: ended,
        entitiesTracked: snap.entities.length,
        activeGoal: snap.goal?.type.name,
        activeDraft: snap.draft?.id,
        pendingItems: snap.pendingItems,
        status: snap.status.labelPt,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
