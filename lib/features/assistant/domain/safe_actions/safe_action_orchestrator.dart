import '../decision/decision_explanation.dart';
import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import '../planning/plan_status.dart';
import 'safe_action.dart';
import 'safe_action_policy.dart';
import 'safe_action_request.dart';
import 'safe_action_status.dart';
import 'safe_action_summary.dart';

/// Bundle for [LocalSafeActionOrchestrator] (never executes).
class SafeActionOrchestratorInput {
  const SafeActionOrchestratorInput({
    required this.plan,
    required this.explanation,
    required this.draft,
    required this.capabilityEnabled,
    this.origin = 'assistant.pipeline',
  });

  final ExecutionPlan plan;
  final DecisionExplanation explanation;
  final DraftAction draft;
  final bool capabilityEnabled;
  final String origin;
}

/// CP-2 / CP-3 — builds SafeActionRequest after validation gates.
abstract class SafeActionOrchestrator {
  SafeAction? orchestrate(SafeActionOrchestratorInput input, {DateTime? at});
}

class LocalSafeActionOrchestrator implements SafeActionOrchestrator {
  const LocalSafeActionOrchestrator({
    this.policy = const LocalSafeActionPolicy(),
  });

  final SafeActionPolicy policy;

  @override
  SafeAction? orchestrate(SafeActionOrchestratorInput input, {DateTime? at}) {
    final createdAt = (at ?? DateTime.now()).toUtc();
    final draftValid =
        !input.draft.validation.hasError && input.draft.confirmationRequired;
    final planValid =
        input.plan.status != PlanStatus.blocked ||
        input.plan.steps.any((s) => s.status != PlanStatus.blocked);
    // Plan is valid if it exists with steps and is not entirely unknown/empty.
    final planOk =
        input.plan.steps.isNotEmpty &&
        input.plan.planId.isNotEmpty &&
        (input.plan.status == PlanStatus.ready ||
            input.plan.status == PlanStatus.waiting ||
            input.plan.status == PlanStatus.blocked);

    final policyResult = policy.evaluate(
      SafeActionPolicyInput(
        capabilityEnabled: input.capabilityEnabled,
        hasPlan: planOk,
        hasDecision: true,
        hasEvidence:
            input.explanation.evidence.isNotEmpty &&
            !input.explanation.insufficientEvidence,
        draftValid: draftValid,
        planValid: planOk && planValid,
        confirmationRequired: true,
      ),
    );

    if (policyResult.hasError) {
      // Still produce a request in rejected-ready form? PLAY says produce
      // SafeActionRequest — create with waiting or keep null.
      // Spec: Produzir SafeActionRequest after validating — on error we still
      // return a ticket marked so review can see validationResult.
      final actionId =
          'sa-${input.draft.id}-${createdAt.millisecondsSinceEpoch}';
      final request = SafeActionRequest(
        actionId: actionId,
        origin: input.origin,
        requestedOperation: 'orchestrate:${input.draft.type.name}',
        affectedEntities: [
          'plan:${input.plan.planId}',
          'draft:${input.draft.id}',
          'decision:${input.explanation.id}',
          ...input.explanation.affectedEntities,
        ],
        requiresConfirmation: true,
        validationResult: policyResult,
        createdAt: createdAt,
        status: SafeActionRequestStatus.rejected,
        planId: input.plan.planId,
        draftId: input.draft.id,
        explanationId: input.explanation.id,
      );
      return SafeAction(
        request: request,
        summary: SafeActionSummary.fromRequest(request),
        updatedAt: createdAt,
      );
    }

    final actionId = 'sa-${input.draft.id}-${createdAt.millisecondsSinceEpoch}';
    final request = SafeActionRequest(
      actionId: actionId,
      origin: input.origin,
      requestedOperation: 'confirm:${input.draft.type.name}',
      affectedEntities: [
        'plan:${input.plan.planId}',
        'draft:${input.draft.id}',
        'decision:${input.explanation.id}',
        ...input.explanation.affectedEntities,
      ],
      requiresConfirmation: true,
      validationResult: policyResult,
      createdAt: createdAt,
      status: SafeActionRequestStatus.waitingConfirmation,
      planId: input.plan.planId,
      draftId: input.draft.id,
      explanationId: input.explanation.id,
    );

    return SafeAction(
      request: request,
      summary: SafeActionSummary.fromRequest(request),
      updatedAt: createdAt,
    );
  }
}
