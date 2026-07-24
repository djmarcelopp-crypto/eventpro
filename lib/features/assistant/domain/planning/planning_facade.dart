import '../drafts/draft_action.dart';
import '../drafts/draft_builder.dart';
import '../drafts/draft_types.dart';
import 'execution_plan.dart';
import 'execution_planner.dart';
import 'goal.dart';
import 'goal_interpreter.dart';
import 'goal_type.dart';
import 'plan_status.dart';
import 'plan_step.dart';
import 'planning_observation.dart';

/// Result of Planner → Draft Builder handoff (never executes).
class PlanningDraftHandoff {
  const PlanningDraftHandoff({
    required this.goal,
    required this.plan,
    required this.draft,
  });

  final Goal goal;
  final ExecutionPlan plan;
  final DraftAction draft;

  Map<String, Object?> toDeterministicMap() => {
    'goalId': goal.id,
    'planId': plan.planId,
    'draftId': draft.id,
    'goalType': goal.type.name,
    'draftType': draft.type.name,
    'executes': false,
    'next': 'Draft preview → validate → confirmation → Safe Action',
  };
}

/// CP-7 — facade: Conversation → Goal → Plan → (optional) Draft.
class LocalPlanningFacade {
  LocalPlanningFacade({
    GoalInterpreter? interpreter,
    ExecutionPlanner? planner,
    LocalDraftBuilder? draftBuilder,
    PlanningObserver? observer,
    DateTime Function()? clock,
    this.canExecutionPlanning = false,
    this.canCreateDraftActions = false,
  }) : _interpreter = interpreter ?? const LocalGoalInterpreter(),
       _planner = planner ?? const LocalExecutionPlanner(),
       _draftBuilder = draftBuilder ?? const LocalDraftBuilder(),
       _observer = observer ?? const NoopPlanningObserver(),
       _clock = clock ?? DateTime.now;

  final bool canExecutionPlanning;
  final bool canCreateDraftActions;
  final GoalInterpreter _interpreter;
  final ExecutionPlanner _planner;
  final LocalDraftBuilder _draftBuilder;
  final PlanningObserver _observer;
  final DateTime Function() _clock;

  final Map<String, ExecutionPlan> _plans = {};
  final Map<String, Goal> _goals = {};

  Goal interpretGoal(GoalInterpretRequest request, {String? tool}) {
    final started = _clock().toUtc();
    final goal = _interpreter.interpret(request, createdAt: started);
    _goals[goal.id] = goal;
    _observeGoal(goal, started, tool ?? 'assistant.goal');
    return goal;
  }

  ExecutionPlan createPlan({
    required Goal goal,
    PlanningContext? context,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final plan = _planner.plan(
      goal: goal,
      context:
          context ??
          PlanningContext(
            capabilitiesEnabled: canExecutionPlanning,
            canCreateDraftActions: canCreateDraftActions,
          ),
      createdAt: started,
    );
    _plans[plan.planId] = plan;
    _observePlan(plan, started, tool ?? 'assistant.plan');
    return plan;
  }

  /// Conversation → Goal → Plan (no draft yet).
  ExecutionPlan planFromConversation({
    required String sourceText,
    PlanningInputChannel channel = PlanningInputChannel.chat,
    String? tool,
  }) {
    final goal = interpretGoal(
      GoalInterpretRequest(channel: channel, sourceText: sourceText),
      tool: 'assistant.goal',
    );
    return createPlan(goal: goal, tool: tool ?? 'assistant.executionPlan');
  }

  PlanSummaryView planSummary(String planId, {String? tool}) {
    final started = _clock().toUtc();
    final plan = _requirePlan(planId);
    _observePlan(plan, started, tool ?? 'assistant.planSummary');
    return PlanSummaryView(plan: plan);
  }

  PlanStep? nextStep(String planId, {String? tool}) {
    final started = _clock().toUtc();
    final plan = _requirePlan(planId);
    _observePlan(plan, started, tool ?? 'assistant.nextStep');
    return plan.nextStep;
  }

  ExecutionPlan? getPlan(String planId) => _plans[planId];

  Goal? getGoal(String goalId) => _goals[goalId];

  /// CP-7 / CP-12 — Planner → Draft Builder integration (no SafeAction.execute).
  PlanningDraftHandoff buildDraftFromPlan({
    required String planId,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final started = _clock().toUtc();
    final plan = _requirePlan(planId);
    final goal = plan.goalId != null ? _goals[plan.goalId!] : null;
    final draftType = LocalExecutionPlanner.draftTypeFor(plan.goalType);
    if (draftType == null) {
      throw StateError('Cannot build draft for unknown goal type');
    }
    final draft = _draftBuilder.build(
      DraftBuildRequest(
        channel: DraftInputChannel.chat,
        type: draftType,
        sourceText: goal?.sourceText ?? plan.summary.headline,
        proposedFields: proposedFields.isEmpty
            ? _defaultFields(draftType, goal?.sourceText ?? '')
            : proposedFields,
      ),
      createdAt: started,
    );
    _observePlan(plan, started, tool ?? 'assistant.executionPlan');
    return PlanningDraftHandoff(
      goal:
          goal ??
          Goal(
            id: plan.goalId ?? 'goal-orphan',
            type: plan.goalType,
            title: plan.goalType.labelPt,
            channel: PlanningInputChannel.chat,
            createdAt: started,
          ),
      plan: plan,
      draft: draft,
    );
  }

  Map<String, Object?> statusMap() => {
    'enabled': canExecutionPlanning,
    'executes': false,
    'persists': false,
    'requiresConfirmation': true,
    'usesExternalAi': false,
  };

  ExecutionPlan _requirePlan(String planId) {
    final plan = _plans[planId];
    if (plan == null) throw StateError('Plan not found: $planId');
    return plan;
  }

  Map<String, Object?> _defaultFields(DraftType type, String source) {
    return switch (type) {
      DraftType.client => {'name': source.isEmpty ? 'Cliente' : source},
      DraftType.event => {
        'title': source.isEmpty ? 'Evento' : source,
        'date': 'TBD',
      },
      DraftType.contract => {
        'party': source.isEmpty ? 'Parte' : source,
        'startDate': 'TBD',
      },
      DraftType.product => {
        'name': source.isEmpty ? 'Produto' : source,
        'sku': 'SKU-PLAN',
      },
      DraftType.equipment => {
        'name': source.isEmpty ? 'Equipamento' : source,
        'category': 'geral',
      },
      DraftType.agenda => {
        'title': source.isEmpty ? 'Visita' : source,
        'startAt': 'TBD',
      },
      DraftType.package => {'name': 'Pacote', 'items': '[]'},
      DraftType.supplier => {'name': 'Fornecedor'},
    };
  }

  void _observeGoal(Goal goal, DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      PlanningObservation(
        timestamp: ended,
        goalType: goal.type.name,
        stepsGenerated: 0,
        blockedSteps: 0,
        requiresConfirmation: true,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }

  void _observePlan(ExecutionPlan plan, DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      PlanningObservation(
        timestamp: ended,
        goalType: plan.goalType.name,
        stepsGenerated: plan.steps.length,
        blockedSteps: plan.blockedSteps,
        requiresConfirmation: plan.requiresConfirmation,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}

/// Thin view for planSummary tool.
class PlanSummaryView {
  const PlanSummaryView({required this.plan});

  final ExecutionPlan plan;

  Map<String, Object?> toDeterministicMap() => {
    ...plan.summary.toDeterministicMap(),
    'planId': plan.planId,
    'estimatedActions': plan.estimatedActions,
    'status': plan.status.labelPt,
    'executes': false,
  };
}
