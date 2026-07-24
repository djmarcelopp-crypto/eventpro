import '../context/context_facade.dart';
import '../context/conversation_context.dart';
import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../planning/plan_status.dart';
import 'decision_confidence.dart';
import 'decision_engine.dart';
import 'decision_explanation.dart';
import 'decision_observation.dart';

/// Planner → Explanation → Draft handoff (never executes).
class DecisionPlanningHandoff {
  const DecisionPlanningHandoff({
    required this.contextHandoff,
    required this.explanation,
  });

  final ContextPlanningHandoff contextHandoff;
  final DecisionExplanation explanation;

  Goal get goal => contextHandoff.goal;
  ExecutionPlan get plan => contextHandoff.plan;
  DraftAction get draft => contextHandoff.draft;
  ConversationContext get context => contextHandoff.context;

  Map<String, Object?> toDeterministicMap() => {
    'goalId': goal.id,
    'planId': plan.planId,
    'draftId': draft.id,
    'explanationId': explanation.id,
    'confidence': explanation.confidence.labelPt,
    'invented': false,
    'executes': false,
    'next': 'Preview → Validation → Confirmation → Safe Action',
  };
}

/// CP-6 / CP-7 — facade for plan decision explanations.
class LocalDecisionFacade {
  LocalDecisionFacade({
    DecisionEngine? engine,
    LocalContextFacade? contextFacade,
    DecisionObserver? observer,
    DateTime Function()? clock,
    this.canExplainPlans = false,
  }) : _engine = engine ?? const LocalDecisionEngine(),
       _context =
           contextFacade ??
           LocalContextFacade(clock: clock, canConversationContext: true),
       _observer = observer ?? const NoopDecisionObserver(),
       _clock = clock ?? DateTime.now;

  final bool canExplainPlans;
  final DecisionEngine _engine;
  final LocalContextFacade _context;
  final DecisionObserver _observer;
  final DateTime Function() _clock;

  DecisionExplanation? _last;

  DecisionExplanation? get lastExplanation => _last;

  DecisionExplanation explain({
    ConversationContext? context,
    Goal? goal,
    ExecutionPlan? plan,
    DraftAction? draft,
    List<String> capabilitiesUsed = const [],
    String? tool,
  }) {
    final started = _clock().toUtc();
    final explanation = _engine.explain(
      DecisionEngineInput(
        context: context,
        goal: goal,
        plan: plan,
        draft: draft,
        capabilitiesUsed: capabilitiesUsed,
      ),
      at: started,
    );
    _last = explanation;
    _observe(explanation, started, tool ?? 'assistant.explainPlan');
    return explanation;
  }

  DecisionExplanation whyPlan({String? tool}) {
    final last = _last;
    if (last == null) {
      return explain(tool: tool ?? 'assistant.whyPlan');
    }
    final started = _clock().toUtc();
    _observe(last, started, tool ?? 'assistant.whyPlan');
    return last;
  }

  List<Map<String, Object?>> planEvidence({String? tool}) {
    final started = _clock().toUtc();
    final last = _last ?? explain(tool: tool);
    _observe(last, started, tool ?? 'assistant.planEvidence');
    return last.evidence.map((e) => e.toDeterministicMap()).toList();
  }

  String planConfidence({String? tool}) {
    final started = _clock().toUtc();
    final last = _last ?? explain(tool: tool);
    _observe(last, started, tool ?? 'assistant.planConfidence');
    return last.confidence.labelPt;
  }

  List<Map<String, Object?>> planReasoning({String? tool}) {
    final started = _clock().toUtc();
    final last = _last ?? explain(tool: tool);
    _observe(last, started, tool ?? 'assistant.planReasoning');
    return last.reasoning.map((r) => r.toDeterministicMap()).toList();
  }

  /// CP-6 — Context → Goal → Plan → Explanation → Draft (no SafeAction.execute).
  DecisionPlanningHandoff runExplainedFlow({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? tool,
  }) {
    final started = _clock().toUtc();
    final handoff = _context.runOperationalFlow(
      sourceText: sourceText,
      proposedFields: proposedFields,
      channel: PlanningInputChannel.chat,
    );
    final explanation = explain(
      context: handoff.context,
      goal: handoff.goal,
      plan: handoff.plan,
      draft: handoff.draft,
      capabilitiesUsed: handoff.context.capabilitiesUsed,
      tool: tool ?? 'assistant.explainPlan',
    );
    _observe(explanation, started, tool ?? 'assistant.explainPlan');
    return DecisionPlanningHandoff(
      contextHandoff: handoff,
      explanation: explanation,
    );
  }

  Map<String, Object?> statusMap() => {
    'enabled': canExplainPlans,
    'invented': false,
    'executes': false,
    'usesExternalAi': false,
  };

  void _observe(
    DecisionExplanation explanation,
    DateTime started,
    String tool,
  ) {
    final ended = _clock().toUtc();
    _observer.record(
      DecisionObservation(
        timestamp: ended,
        reasonCount: explanation.reasoning.length,
        evidenceCount: explanation.evidence.length,
        confidence: explanation.confidence.labelPt,
        entitiesReferenced: explanation.affectedEntities,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
