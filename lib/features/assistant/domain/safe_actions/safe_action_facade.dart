import '../decision/decision.dart';
import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import 'safe_action.dart';
import 'safe_action_observation.dart';
import 'safe_action_orchestrator.dart';
import 'safe_action_request.dart';
import 'safe_action_result.dart';
import 'safe_action_status.dart';
import 'safe_action_summary.dart';

/// Full pipeline handoff ending at Safe Action Request (executor = future).
class SafeActionPipelineHandoff {
  const SafeActionPipelineHandoff({
    required this.decisionHandoff,
    required this.safeAction,
  });

  final DecisionPlanningHandoff decisionHandoff;
  final SafeAction safeAction;

  ExecutionPlan get plan => decisionHandoff.plan;
  DecisionExplanation get explanation => decisionHandoff.explanation;
  DraftAction get draft => decisionHandoff.draft;
  SafeActionRequest get request => safeAction.request;

  Map<String, Object?> toDeterministicMap() => {
    'planId': plan.planId,
    'draftId': draft.id,
    'explanationId': explanation.id,
    'actionId': safeAction.actionId,
    'status': safeAction.status.labelPt,
    'executes': false,
    'persists': false,
    'next': 'Confirmation → Executor (FUTURO)',
  };
}

/// CP-7 — facade: Decision → Safe Action orchestration (no execute).
class LocalSafeActionFacade {
  LocalSafeActionFacade({
    SafeActionOrchestrator? orchestrator,
    LocalDecisionFacade? decisionFacade,
    SafeActionObserver? observer,
    DateTime Function()? clock,
    this.canSafeActionOrchestration = false,
  }) : _orchestrator = orchestrator ?? const LocalSafeActionOrchestrator(),
       _decision =
           decisionFacade ??
           LocalDecisionFacade(clock: clock, canExplainPlans: true),
       _observer = observer ?? const NoopSafeActionObserver(),
       _clock = clock ?? DateTime.now;

  final bool canSafeActionOrchestration;
  final SafeActionOrchestrator _orchestrator;
  final LocalDecisionFacade _decision;
  final SafeActionObserver _observer;
  final DateTime Function() _clock;

  final Map<String, SafeAction> _actions = {};
  int _created = 0;
  int _approved = 0;
  int _rejected = 0;
  int _expired = 0;

  SafeAction? createFromArtifacts({
    required ExecutionPlan plan,
    required DecisionExplanation explanation,
    required DraftAction draft,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final action = _orchestrator.orchestrate(
      SafeActionOrchestratorInput(
        plan: plan,
        explanation: explanation,
        draft: draft,
        capabilityEnabled: canSafeActionOrchestration,
      ),
      at: started,
    );
    if (action == null) {
      _observe(started, tool ?? 'assistant.safeAction');
      return null;
    }
    _actions[action.actionId] = action;
    _created++;
    if (action.status == SafeActionRequestStatus.rejected) {
      _rejected++;
    }
    _observe(started, tool ?? 'assistant.safeAction');
    return action;
  }

  SafeAction? reviewAction(String actionId, {String? tool}) {
    final started = _clock().toUtc();
    final action = _actions[actionId];
    _observe(started, tool ?? 'assistant.reviewAction');
    return action;
  }

  SafeActionResult approveAction(String actionId, {String? tool}) {
    final started = _clock().toUtc();
    final current = _actions[actionId];
    if (current == null) {
      _observe(started, tool ?? 'assistant.approveAction');
      return SafeActionResult(
        actionId: actionId,
        status: SafeActionRequestStatus.rejected,
        message: 'Action not found.',
        at: started,
      );
    }
    if (current.request.validationResult.hasError) {
      _observe(started, tool ?? 'assistant.approveAction');
      return SafeActionResult(
        actionId: actionId,
        status: current.status,
        message: 'Cannot approve: validation ERROR.',
        at: started,
        request: current.request,
      );
    }
    // User confirmation accepted → READY_FOR_EXECUTION (executor = future).
    // Never call SafeAction.execute / INT-012 execute.
    final readyRequest = current.request.copyWith(
      status: SafeActionRequestStatus.readyForExecution,
    );
    final stored = current.copyWith(
      request: readyRequest,
      summary: SafeActionSummary.fromRequest(readyRequest),
      updatedAt: started,
    );
    _actions[actionId] = stored;
    _approved++;
    _observe(started, tool ?? 'assistant.approveAction');
    return SafeActionResult(
      actionId: actionId,
      status: SafeActionRequestStatus.readyForExecution,
      message:
          'Aprovado para executor futuro. Nenhuma execução realizada nesta sprint.',
      at: started,
      request: stored.request,
    );
  }

  SafeActionResult rejectAction(String actionId, {String? tool}) {
    final started = _clock().toUtc();
    final current = _actions[actionId];
    if (current == null) {
      _observe(started, tool ?? 'assistant.rejectAction');
      return SafeActionResult(
        actionId: actionId,
        status: SafeActionRequestStatus.rejected,
        message: 'Action not found.',
        at: started,
      );
    }
    final rejected = current.copyWith(
      request: current.request.copyWith(
        status: SafeActionRequestStatus.rejected,
      ),
      summary: SafeActionSummary.fromRequest(
        current.request.copyWith(status: SafeActionRequestStatus.rejected),
      ),
      updatedAt: started,
    );
    _actions[actionId] = rejected;
    _rejected++;
    _observe(started, tool ?? 'assistant.rejectAction');
    return SafeActionResult(
      actionId: actionId,
      status: SafeActionRequestStatus.rejected,
      message: 'Safe Action rejeitada (sem execução).',
      at: started,
      request: rejected.request,
    );
  }

  List<SafeAction> pendingActions({String? tool}) {
    final started = _clock().toUtc();
    final pending =
        _actions.values
            .where(
              (a) =>
                  a.status == SafeActionRequestStatus.waitingConfirmation ||
                  a.status == SafeActionRequestStatus.readyForExecution,
            )
            .toList()
          ..sort((a, b) => a.request.createdAt.compareTo(b.request.createdAt));
    _observe(started, tool ?? 'assistant.pendingActions');
    return List.unmodifiable(pending);
  }

  SafeActionResult expireAction(String actionId) {
    final started = _clock().toUtc();
    final current = _actions[actionId];
    if (current == null) {
      return SafeActionResult(
        actionId: actionId,
        status: SafeActionRequestStatus.expired,
        message: 'Action not found.',
        at: started,
      );
    }
    final expired = current.copyWith(
      request: current.request.copyWith(
        status: SafeActionRequestStatus.expired,
      ),
      updatedAt: started,
    );
    _actions[actionId] = expired;
    _expired++;
    _observe(started, 'assistant.safeAction');
    return SafeActionResult(
      actionId: actionId,
      status: SafeActionRequestStatus.expired,
      message: 'Safe Action expirada (sem execução).',
      at: started,
      request: expired.request,
    );
  }

  /// Planner → Decision → Draft → Safe Action (no executor).
  SafeActionPipelineHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final started = _clock().toUtc();
    final decisionHandoff = _decision.runExplainedFlow(
      sourceText: sourceText,
      proposedFields: proposedFields,
    );
    final action = createFromArtifacts(
      plan: decisionHandoff.plan,
      explanation: decisionHandoff.explanation,
      draft: decisionHandoff.draft,
      tool: tool ?? 'assistant.safeAction',
    );
    _observe(started, tool ?? 'assistant.safeAction');
    return SafeActionPipelineHandoff(
      decisionHandoff: decisionHandoff,
      safeAction: action!,
    );
  }

  Map<String, Object?> statusMap() => {
    'enabled': canSafeActionOrchestration,
    'executes': false,
    'persists': false,
    'executor': 'FUTURO',
    'usesExternalAi': false,
  };

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    final pending = _actions.values
        .where(
          (a) =>
              a.status == SafeActionRequestStatus.waitingConfirmation ||
              a.status == SafeActionRequestStatus.readyForExecution,
        )
        .length;
    _observer.record(
      SafeActionObservation(
        timestamp: ended,
        actionsCreated: _created,
        actionsApproved: _approved,
        actionsRejected: _rejected,
        expiredRequests: _expired,
        pendingRequests: pending,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
