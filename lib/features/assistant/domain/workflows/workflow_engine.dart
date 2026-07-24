import '../context/conversation_context.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../planning/goal_type.dart';
import '../planning/plan_status.dart';
import '../safe_actions/safe_action_status.dart';
import 'workflow.dart';
import 'workflow_state.dart';
import 'workflow_step.dart';
import 'workflow_summary.dart';
import 'workflow_type.dart';

/// Linked artifact ids for one coordinated unit inside a workflow.
class WorkflowArtifactLink {
  const WorkflowArtifactLink({
    this.goal,
    this.plan,
    this.draftId,
    this.safeActionId,
    this.safeActionStatus,
    this.title,
  });

  final Goal? goal;
  final ExecutionPlan? plan;
  final String? draftId;
  final String? safeActionId;
  final SafeActionRequestStatus? safeActionStatus;
  final String? title;
}

/// Input for [LocalWorkflowEngine].
class WorkflowEngineInput {
  const WorkflowEngineInput({
    this.context,
    this.goals = const [],
    this.plans = const [],
    this.links = const [],
    this.typeHint,
    this.capabilityEnabled = false,
  });

  final ConversationContext? context;
  final List<Goal> goals;
  final List<ExecutionPlan> plans;
  final List<WorkflowArtifactLink> links;
  final OperationalWorkflowType? typeHint;
  final bool capabilityEnabled;
}

/// CP-2 — builds [OperationalWorkflow] from goals/plans/context (never executes).
abstract class WorkflowEngine {
  OperationalWorkflow build(WorkflowEngineInput input, {DateTime? at});
}

class LocalWorkflowEngine implements WorkflowEngine {
  const LocalWorkflowEngine();

  @override
  OperationalWorkflow build(WorkflowEngineInput input, {DateTime? at}) {
    final createdAt = (at ?? DateTime.now()).toUtc();
    final type = input.typeHint ?? _inferType(input);
    var steps = _buildSteps(input);
    if (!input.capabilityEnabled && steps.isNotEmpty) {
      steps = [
        for (final s in steps)
          s.copyWith(
            status: OperationalWorkflowStepStatus.blocked,
            blockedReason: 'canOperationalWorkflow=false',
          ),
      ];
    }
    final state = _deriveState(steps, input.capabilityEnabled);
    final summary = buildSummary(type: type, state: state, steps: steps);

    return OperationalWorkflow(
      id: 'wf-${type.name}-${createdAt.millisecondsSinceEpoch}',
      type: type,
      state: state,
      steps: List.unmodifiable(steps),
      summary: summary,
      createdAt: createdAt,
      sessionId: input.context?.sessionId,
      goalIds: {
        ...input.goals.map((g) => g.id),
        ...input.links.map((l) => l.goal?.id).whereType<String>(),
      }.toList(),
      planIds: {
        ...input.plans.map((p) => p.planId),
        ...input.links.map((l) => l.plan?.planId).whereType<String>(),
      }.toList(),
    );
  }

  /// Rebuild summary after step/state mutations (cancel, advance).
  static OperationalWorkflowSummary buildSummary({
    required OperationalWorkflowType type,
    required OperationalWorkflowState state,
    required List<OperationalWorkflowStep> steps,
  }) {
    OperationalWorkflowStep? current;
    for (final s in steps) {
      if (s.status == OperationalWorkflowStepStatus.active ||
          s.status == OperationalWorkflowStepStatus.waitingConfirmation) {
        current = s;
        break;
      }
    }
    current ??= () {
      for (final s in steps) {
        if (s.status == OperationalWorkflowStepStatus.pending) return s;
      }
      return steps.isEmpty ? null : steps.first;
    }();

    String nextLabel = 'Nenhuma';
    if (current != null) {
      final idx = steps.indexWhere((s) => s.id == current!.id);
      for (var i = idx + 1; i < steps.length; i++) {
        if (steps[i].status != OperationalWorkflowStepStatus.completed &&
            steps[i].status != OperationalWorkflowStepStatus.cancelled) {
          nextLabel = steps[i].title.isEmpty ? steps[i].id : steps[i].title;
          break;
        }
      }
    }

    final pending = steps
        .where(
          (s) =>
              s.status == OperationalWorkflowStepStatus.pending ||
              s.status == OperationalWorkflowStepStatus.waitingConfirmation,
        )
        .map((s) => s.title.isEmpty ? s.id : s.title)
        .toList();
    final blockers = steps
        .where((s) => s.status == OperationalWorkflowStepStatus.blocked)
        .map((s) => s.blockedReason ?? s.id)
        .toList();

    return OperationalWorkflowSummary.build(
      type: type,
      state: state,
      currentStepLabel: current == null
          ? 'Nenhuma'
          : (current.title.isEmpty ? current.id : current.title),
      pendingItems: pending,
      blockers: blockers,
      nextStepLabel: nextLabel,
    );
  }

  OperationalWorkflowType _inferType(WorkflowEngineInput input) {
    Goal? goal;
    if (input.goals.isNotEmpty) {
      goal = input.goals.first;
    } else {
      for (final link in input.links) {
        if (link.goal != null) {
          goal = link.goal;
          break;
        }
      }
    }
    if (goal == null) return OperationalWorkflowType.custom;
    return switch (goal.type) {
      GoalType.registerClient => OperationalWorkflowType.registerClient,
      GoalType.createEvent => OperationalWorkflowType.newEvent,
      GoalType.createContract => OperationalWorkflowType.contract,
      GoalType.createProduct => OperationalWorkflowType.sale,
      GoalType.registerEquipment => OperationalWorkflowType.equipment,
      GoalType.scheduleVisit => OperationalWorkflowType.agenda,
      GoalType.registerOpportunity => OperationalWorkflowType.sale,
      GoalType.unknown => OperationalWorkflowType.custom,
    };
  }

  List<OperationalWorkflowStep> _buildSteps(WorkflowEngineInput input) {
    final steps = <OperationalWorkflowStep>[];

    if (input.links.isNotEmpty) {
      var i = 0;
      for (final link in input.links) {
        i++;
        final stepStatus = _stepStatusFromLink(link);
        final deps = i == 1 ? const <String>[] : ['step-${i - 1}'];
        steps.add(
          OperationalWorkflowStep(
            id: 'step-$i',
            goalId: link.goal?.id,
            planId: link.plan?.planId,
            draftId: link.draftId,
            safeActionId: link.safeActionId,
            status: stepStatus,
            dependencies: deps,
            title:
                link.title ??
                link.goal?.type.labelPt ??
                link.plan?.goalType.labelPt ??
                'Etapa $i',
            blockedReason: link.plan?.status == PlanStatus.blocked
                ? 'plan_blocked'
                : null,
          ),
        );
      }
      return steps;
    }

    final goals = input.goals;
    final plans = input.plans;
    final count = goals.isNotEmpty
        ? goals.length
        : (plans.isNotEmpty ? plans.length : 1);

    for (var n = 0; n < count; n++) {
      final goal = n < goals.length ? goals[n] : null;
      final plan = n < plans.length ? plans[n] : null;
      final blocked = plan?.status == PlanStatus.blocked;
      steps.add(
        OperationalWorkflowStep(
          id: 'step-${n + 1}',
          goalId: goal?.id,
          planId: plan?.planId,
          status: blocked
              ? OperationalWorkflowStepStatus.blocked
              : (n == 0
                    ? OperationalWorkflowStepStatus.active
                    : OperationalWorkflowStepStatus.pending),
          dependencies: n == 0 ? const [] : ['step-$n'],
          title:
              goal?.type.labelPt ?? plan?.goalType.labelPt ?? 'Etapa ${n + 1}',
          blockedReason: blocked ? 'plan_blocked' : null,
        ),
      );
    }
    return steps;
  }

  OperationalWorkflowStepStatus _stepStatusFromLink(WorkflowArtifactLink link) {
    if (link.safeActionStatus == SafeActionRequestStatus.waitingConfirmation) {
      return OperationalWorkflowStepStatus.waitingConfirmation;
    }
    if (link.safeActionStatus == SafeActionRequestStatus.readyForExecution ||
        link.safeActionStatus == SafeActionRequestStatus.approved) {
      return OperationalWorkflowStepStatus.active;
    }
    if (link.safeActionStatus == SafeActionRequestStatus.rejected ||
        link.plan?.status == PlanStatus.blocked) {
      return OperationalWorkflowStepStatus.blocked;
    }
    if (link.plan != null || link.goal != null) {
      return OperationalWorkflowStepStatus.active;
    }
    return OperationalWorkflowStepStatus.pending;
  }

  OperationalWorkflowState _deriveState(
    List<OperationalWorkflowStep> steps,
    bool capabilityEnabled,
  ) {
    if (!capabilityEnabled) return OperationalWorkflowState.blocked;
    if (steps.isEmpty) return OperationalWorkflowState.created;
    if (steps.every(
      (s) => s.status == OperationalWorkflowStepStatus.cancelled,
    )) {
      return OperationalWorkflowState.cancelled;
    }
    if (steps.every(
      (s) => s.status == OperationalWorkflowStepStatus.completed,
    )) {
      return OperationalWorkflowState.completed;
    }
    if (steps.any(
      (s) => s.status == OperationalWorkflowStepStatus.waitingConfirmation,
    )) {
      return OperationalWorkflowState.waitingConfirmation;
    }
    if (steps.any((s) => s.status == OperationalWorkflowStepStatus.blocked)) {
      return OperationalWorkflowState.blocked;
    }
    if (steps.any(
      (s) =>
          s.status == OperationalWorkflowStepStatus.active ||
          s.status == OperationalWorkflowStepStatus.pending,
    )) {
      return OperationalWorkflowState.inProgress;
    }
    return OperationalWorkflowState.created;
  }
}
