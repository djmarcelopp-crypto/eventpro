import '../decision/decision_confidence.dart';
import '../planning/goal_type.dart';
import '../safe_actions/safe_action_facade.dart';
import '../safe_actions/safe_action_status.dart';
import '../timeline/timeline_engine.dart';
import '../timeline/timeline_entry.dart';
import '../timeline/timeline_event.dart';
import '../timeline/timeline_type.dart';
import 'workflow.dart';
import 'workflow_engine.dart';
import 'workflow_observation.dart';
import 'workflow_state.dart';
import 'workflow_step.dart';
import 'workflow_summary.dart';
import 'workflow_type.dart';

/// Full pipeline handoff ending at Operational Workflow (executor = future).
class OperationalWorkflowHandoff {
  const OperationalWorkflowHandoff({
    required this.safeActionHandoff,
    required this.workflow,
    this.timelineEntries = const [],
  });

  final SafeActionPipelineHandoff safeActionHandoff;
  final OperationalWorkflow workflow;
  final List<TimelineEntry> timelineEntries;

  Map<String, Object?> toDeterministicMap() => {
    'workflowId': workflow.id,
    'type': workflow.type.name,
    'state': workflow.state.labelPt,
    'goalId': safeActionHandoff.decisionHandoff.goal.id,
    'planId': safeActionHandoff.plan.planId,
    'draftId': safeActionHandoff.draft.id,
    'safeActionId': safeActionHandoff.safeAction.actionId,
    'timelineEntries': timelineEntries.length,
    'executes': false,
    'persists': false,
    'next': 'Confirmation → Executor (FUTURO)',
  };
}

/// CP-10 — facade: Context → Goals → Planner → Decision → Draft → Safe → Workflow.
///
/// Workflow only coordinates; never executes ERP writes.
/// Optional INT-030 timeline append when [canOperationalTimeline] is true.
class LocalWorkflowFacade {
  LocalWorkflowFacade({
    WorkflowEngine? engine,
    LocalSafeActionFacade? safeActionFacade,
    WorkflowObserver? observer,
    LocalTimelineEngine? timelineEngine,
    DateTime Function()? clock,
    this.canOperationalWorkflow = false,
    this.canOperationalTimeline = false,
  }) : _engine = engine ?? const LocalWorkflowEngine(),
       _safeActions =
           safeActionFacade ??
           LocalSafeActionFacade(
             clock: clock,
             canSafeActionOrchestration: true,
           ),
       _observer = observer ?? const NoopWorkflowObserver(),
       _timeline = timelineEngine ?? LocalTimelineEngine(clock: clock),
       _clock = clock ?? DateTime.now;

  final bool canOperationalWorkflow;
  final bool canOperationalTimeline;
  final WorkflowEngine _engine;
  final LocalSafeActionFacade _safeActions;
  final WorkflowObserver _observer;
  final LocalTimelineEngine _timeline;
  final DateTime Function() _clock;

  LocalTimelineEngine get timelineEngine => _timeline;

  final Map<String, OperationalWorkflow> _workflows = {};
  OperationalWorkflow? _last;

  OperationalWorkflow? get lastWorkflow => _last;

  OperationalWorkflow? get(String workflowId) => _workflows[workflowId];

  /// Conversation → Context → Goals → Planner → Decision → Draft → Safe → Workflow.
  OperationalWorkflowHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    OperationalWorkflowType? typeHint,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final safeHandoff = _safeActions.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      tool: tool ?? 'assistant.workflow',
    );

    final workflow = _engine.build(
      WorkflowEngineInput(
        context: safeHandoff.decisionHandoff.context,
        goals: [safeHandoff.decisionHandoff.goal],
        plans: [safeHandoff.plan],
        links: [
          WorkflowArtifactLink(
            goal: safeHandoff.decisionHandoff.goal,
            plan: safeHandoff.plan,
            draftId: safeHandoff.draft.id,
            safeActionId: safeHandoff.safeAction.actionId,
            safeActionStatus: safeHandoff.safeAction.status,
            title: safeHandoff.decisionHandoff.goal.type.labelPt,
          ),
        ],
        typeHint: typeHint,
        capabilityEnabled: canOperationalWorkflow,
      ),
      at: started,
    );

    _workflows[workflow.id] = workflow;
    _last = workflow;
    _observe(workflow, started, tool ?? 'assistant.workflow');
    final timelineEntries = _appendTimeline(
      safeHandoff: safeHandoff,
      workflow: workflow,
      at: started,
    );
    return OperationalWorkflowHandoff(
      safeActionHandoff: safeHandoff,
      workflow: workflow,
      timelineEntries: timelineEntries,
    );
  }

  OperationalWorkflow buildFromArtifacts({
    required WorkflowEngineInput input,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final workflow = _engine.build(
      WorkflowEngineInput(
        context: input.context,
        goals: input.goals,
        plans: input.plans,
        links: input.links,
        typeHint: input.typeHint,
        capabilityEnabled: canOperationalWorkflow,
      ),
      at: started,
    );
    _workflows[workflow.id] = workflow;
    _last = workflow;
    _observe(workflow, started, tool ?? 'assistant.workflow');
    return workflow;
  }

  OperationalWorkflowSummary workflowSummary({
    String? workflowId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final wf = _resolve(workflowId);
    _observe(wf, started, tool ?? 'assistant.workflowSummary');
    return wf.summary;
  }

  Map<String, Object?> workflowStatus({String? workflowId, String? tool}) {
    final started = _clock().toUtc();
    final wf = _resolve(workflowId);
    _observe(wf, started, tool ?? 'assistant.workflowStatus');
    return {
      'workflowId': wf.id,
      'state': wf.state.labelPt,
      'type': wf.type.name,
      'currentStep': wf.currentStep?.id,
      'enabled': canOperationalWorkflow,
      'executes': false,
      'persists': false,
    };
  }

  OperationalWorkflowStep? nextWorkflowStep({
    String? workflowId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final wf = _resolve(workflowId);
    _observe(wf, started, tool ?? 'assistant.nextWorkflowStep');
    return wf.nextStep ?? wf.currentStep;
  }

  OperationalWorkflow cancelWorkflow({String? workflowId, String? tool}) {
    final started = _clock().toUtc();
    final current = _resolve(workflowId);
    final cancelledSteps = [
      for (final s in current.steps)
        s.status == OperationalWorkflowStepStatus.completed
            ? s
            : s.copyWith(
                status: OperationalWorkflowStepStatus.cancelled,
                clearBlockedReason: true,
              ),
    ];
    final cancelled = current.copyWith(
      state: OperationalWorkflowState.cancelled,
      steps: cancelledSteps,
      summary: LocalWorkflowEngine.buildSummary(
        type: current.type,
        state: OperationalWorkflowState.cancelled,
        steps: cancelledSteps,
      ),
    );
    _workflows[cancelled.id] = cancelled;
    _last = cancelled;
    _observe(cancelled, started, tool ?? 'assistant.cancelWorkflow');
    return cancelled;
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalWorkflow,
    'executes': false,
    'persists': false,
    'coordinatesOnly': true,
    'usesExternalAi': false,
  };

  OperationalWorkflow _resolve(String? workflowId) {
    if (workflowId != null) {
      final found = _workflows[workflowId];
      if (found != null) return found;
    }
    final last = _last;
    if (last != null) return last;
    final started = _clock().toUtc();
    return _engine.build(
      WorkflowEngineInput(capabilityEnabled: canOperationalWorkflow),
      at: started,
    );
  }

  void _observe(OperationalWorkflow workflow, DateTime started, String tool) {
    final ended = _clock().toUtc();
    final pending = workflow.steps
        .where(
          (s) =>
              s.status == OperationalWorkflowStepStatus.pending ||
              s.status == OperationalWorkflowStepStatus.waitingConfirmation,
        )
        .length;
    _observer.record(
      WorkflowObservation(
        timestamp: ended,
        workflowType: workflow.type,
        steps: workflow.steps.length,
        completedSteps: workflow.completedSteps,
        blockedSteps: workflow.blockedSteps,
        pendingActions: pending,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }

  /// INT-030 — append-only when [canOperationalTimeline]; never executes.
  List<TimelineEntry> _appendTimeline({
    required SafeActionPipelineHandoff safeHandoff,
    required OperationalWorkflow workflow,
    required DateTime at,
  }) {
    if (!canOperationalTimeline) return const [];

    final goal = safeHandoff.decisionHandoff.goal;
    final plan = safeHandoff.plan;
    final draft = safeHandoff.draft;
    final explanation = safeHandoff.explanation;
    final correlationId = workflow.id;
    final relatedWf = workflow.id;
    final relatedGoal = goal.id;
    final relatedDraft = draft.id;

    final events = <TimelineEvent>[
      TimelineEvent(
        type: TimelineType.conversation,
        origin: 'conversation',
        summary: 'Conversa operacional iniciada',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
      TimelineEvent(
        type: TimelineType.workflow,
        origin: 'workflow',
        summary:
            'Workflow ${workflow.type.labelPt} · ${workflow.state.labelPt}',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
      TimelineEvent(
        type: TimelineType.goal,
        origin: 'goal',
        summary: 'Goal: ${goal.type.labelPt}',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
      TimelineEvent(
        type: TimelineType.plan,
        origin: 'planning',
        summary: 'Plan: ${plan.planId}',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
      TimelineEvent(
        type: TimelineType.decision,
        origin: 'decision',
        summary: 'Decision: ${explanation.confidence.labelPt}',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
      TimelineEvent(
        type: TimelineType.draft,
        origin: 'draft',
        summary: 'Draft: ${draft.id}',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
      TimelineEvent(
        type: TimelineType.safeAction,
        origin: 'safeActionRequest',
        summary: 'SafeAction: ${safeHandoff.safeAction.status.labelPt}',
        correlationId: correlationId,
        relatedWorkflow: relatedWf,
        relatedGoal: relatedGoal,
        relatedDraft: relatedDraft,
      ),
    ];

    final appended = <TimelineEntry>[];
    for (final event in events) {
      final entry = _timeline.append(
        TimelineEngineAppendInput(
          event: event,
          capabilityEnabled: canOperationalTimeline,
        ),
        at: at,
      );
      if (entry != null) appended.add(entry);
    }
    return List.unmodifiable(appended);
  }
}
