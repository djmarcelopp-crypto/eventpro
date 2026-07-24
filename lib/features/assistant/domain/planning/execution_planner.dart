import '../drafts/draft_types.dart';
import 'execution_plan.dart';
import 'goal.dart';
import 'goal_type.dart';
import 'plan_status.dart';
import 'plan_step.dart';
import 'plan_summary.dart';

/// Context hints available while planning (conversation only — no ERP write).
class PlanningContext {
  const PlanningContext({
    this.capabilitiesEnabled = false,
    this.canCreateDraftActions = false,
    this.hints = const {},
  });

  final bool capabilitiesEnabled;
  final bool canCreateDraftActions;
  final Map<String, Object?> hints;
}

/// CP-3 — builds [ExecutionPlan] from [Goal] (organization only).
abstract class ExecutionPlanner {
  ExecutionPlan plan({
    required Goal goal,
    PlanningContext context = const PlanningContext(),
    DateTime? createdAt,
  });
}

class LocalExecutionPlanner implements ExecutionPlanner {
  const LocalExecutionPlanner();

  @override
  ExecutionPlan plan({
    required Goal goal,
    PlanningContext context = const PlanningContext(),
    DateTime? createdAt,
  }) {
    final at = (createdAt ?? DateTime.now()).toUtc();
    final steps = _stepsFor(goal, context);
    final blocked = steps.where((s) => s.status == PlanStatus.blocked).length;
    final status = goal.type == GoalType.unknown
        ? PlanStatus.blocked
        : (blocked > 0 ? PlanStatus.blocked : PlanStatus.ready);
    final requiresConfirmation = true;
    final summary = PlanSummary.fromPlan(
      goalType: goal.type,
      status: status,
      stepCount: steps.length,
      blockedCount: blocked,
      requiresConfirmation: requiresConfirmation,
    );

    return ExecutionPlan(
      planId: 'plan-${goal.type.name}-${at.millisecondsSinceEpoch}',
      goalType: goal.type,
      summary: summary,
      steps: List.unmodifiable(steps),
      status: status,
      requiresConfirmation: requiresConfirmation,
      estimatedActions: steps.length,
      createdAt: at,
      goalId: goal.id,
    );
  }

  /// Maps goal → draft type for INT-024 handoff (no execution).
  static DraftType? draftTypeFor(GoalType goalType) => switch (goalType) {
    GoalType.registerClient => DraftType.client,
    GoalType.createEvent => DraftType.event,
    GoalType.createContract => DraftType.contract,
    GoalType.createProduct => DraftType.product,
    GoalType.registerEquipment => DraftType.equipment,
    GoalType.scheduleVisit => DraftType.agenda,
    GoalType.registerOpportunity => DraftType.client,
    GoalType.unknown => null,
  };

  List<PlanStep> _stepsFor(Goal goal, PlanningContext context) {
    if (goal.type == GoalType.unknown) {
      return [
        const PlanStep(
          id: 'step-clarify',
          title: 'Esclarecer objetivo',
          description: 'Objetivo não identificado na conversa.',
          expectedResult: 'GoalType conhecido',
          requiresConfirmation: false,
          status: PlanStatus.blocked,
          blockedReason: 'goal_unknown',
        ),
      ];
    }

    final draftReady =
        context.canCreateDraftActions || context.capabilitiesEnabled;
    final steps = <PlanStep>[
      PlanStep(
        id: 'step-goal',
        title: 'Confirmar objetivo',
        description: 'Validar intenção: ${goal.type.labelPt}.',
        expectedResult: 'Goal confirmado',
        requiresConfirmation: false,
        status: PlanStatus.ready,
      ),
      PlanStep(
        id: 'step-collect',
        title: 'Coletar dados',
        description: 'Reunir campos necessários a partir da conversa.',
        dependencyIds: const ['step-goal'],
        expectedResult: 'Campos propostos',
        requiresConfirmation: false,
        status: PlanStatus.waiting,
      ),
      PlanStep(
        id: 'step-draft',
        title: 'Montar Draft',
        description: 'Gerar DraftAction via Draft Builder (sem executar).',
        dependencyIds: const ['step-collect'],
        expectedResult: 'DraftAction pendente',
        requiresConfirmation: true,
        status: draftReady ? PlanStatus.waiting : PlanStatus.blocked,
        blockedReason: draftReady ? null : 'canCreateDraftActions=false',
      ),
      const PlanStep(
        id: 'step-preview',
        title: 'Pré-visualizar',
        description: 'Exibir campos novos/alterados/faltantes.',
        dependencyIds: ['step-draft'],
        expectedResult: 'DraftPreview',
        requiresConfirmation: false,
        status: PlanStatus.waiting,
      ),
      const PlanStep(
        id: 'step-validate',
        title: 'Validar Draft',
        description: 'Aplicar DraftValidationResult (OK/WARNING/ERROR).',
        dependencyIds: ['step-preview'],
        expectedResult: 'DraftValidationResult',
        requiresConfirmation: false,
        status: PlanStatus.waiting,
      ),
      const PlanStep(
        id: 'step-confirm',
        title: 'Confirmação do usuário',
        description: 'Aguardar confirmação antes da Safe Action.',
        dependencyIds: ['step-validate'],
        expectedResult: 'DraftConfirmationHandoff',
        requiresConfirmation: true,
        status: PlanStatus.waiting,
      ),
      const PlanStep(
        id: 'step-safe',
        title: 'Encaminhar Safe Action',
        description:
            'Handoff para SafeAction.requestConfirmation (sem execute).',
        dependencyIds: ['step-confirm'],
        expectedResult: 'SafeAction ready (não executado)',
        requiresConfirmation: true,
        status: PlanStatus.waiting,
      ),
    ];
    return steps;
  }
}
