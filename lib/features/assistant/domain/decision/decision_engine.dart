import '../context/conversation_context.dart';
import '../context/context_status.dart';
import '../drafts/draft_action.dart';
import '../drafts/draft_types.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../planning/goal_type.dart';
import '../planning/plan_status.dart';
import 'decision_confidence.dart';
import 'decision_evidence.dart';
import 'decision_explanation.dart';
import 'decision_reason.dart';
import 'decision_source.dart';
import 'decision_summary.dart';

/// Input bundle for [LocalDecisionEngine] (only available artifacts).
class DecisionEngineInput {
  const DecisionEngineInput({
    this.context,
    this.goal,
    this.plan,
    this.draft,
    this.capabilitiesUsed = const [],
  });

  final ConversationContext? context;
  final Goal? goal;
  final ExecutionPlan? plan;
  final DraftAction? draft;
  final List<String> capabilitiesUsed;
}

/// CP-2 — builds [DecisionExplanation] from available evidence only.
abstract class DecisionEngine {
  DecisionExplanation explain(DecisionEngineInput input, {DateTime? at});
}

class LocalDecisionEngine implements DecisionEngine {
  const LocalDecisionEngine();

  @override
  DecisionExplanation explain(DecisionEngineInput input, {DateTime? at}) {
    final generatedAt = (at ?? DateTime.now()).toUtc();
    final evidence = _collectEvidence(input);
    final insufficient = evidence.isEmpty;
    final confidence = _confidence(evidence, input);
    final reasoning = _reasons(input, evidence);
    final entities = _affectedEntities(input);
    final recommendations = _recommendations(input, insufficient, confidence);
    final headline = _headline(input, insufficient);

    final summary = DecisionSummary.fromCounts(
      headline: headline,
      confidence: confidence,
      reasonCount: reasoning.length,
      evidenceCount: evidence.length,
      insufficientEvidence: insufficient,
    );

    return DecisionExplanation(
      id: 'decision-${generatedAt.millisecondsSinceEpoch}',
      summary: summary,
      reasoning: List.unmodifiable(reasoning),
      evidence: List.unmodifiable(evidence),
      confidence: confidence,
      affectedEntities: List.unmodifiable(entities),
      recommendations: List.unmodifiable(recommendations),
      generatedAt: generatedAt,
      planId: input.plan?.planId,
      goalId: input.goal?.id ?? input.plan?.goalId,
      draftId: input.draft?.id,
      insufficientEvidence: insufficient,
    );
  }

  List<DecisionEvidence> _collectEvidence(DecisionEngineInput input) {
    final items = <DecisionEvidence>[];
    var i = 0;

    final goal = input.goal;
    if (goal != null) {
      items.add(
        DecisionEvidence(
          id: 'ev-${++i}',
          source: DecisionSourceKind.goal,
          description: 'Objetivo interpretado: ${goal.type.labelPt}.',
          type: DecisionEvidenceType.fact,
          reliability: DecisionEvidenceReliability.high,
          field: 'goalType',
          value: goal.type.name,
        ),
      );
      if (goal.sourceText.trim().isNotEmpty) {
        items.add(
          DecisionEvidence(
            id: 'ev-${++i}',
            source: DecisionSourceKind.conversation,
            description: 'Texto de origem disponível na conversa.',
            type: DecisionEvidenceType.reference,
            reliability: DecisionEvidenceReliability.medium,
            field: 'sourceText',
            value: goal.sourceText,
          ),
        );
      }
    }

    final plan = input.plan;
    if (plan != null) {
      items.add(
        DecisionEvidence(
          id: 'ev-${++i}',
          source: DecisionSourceKind.plan,
          description:
              'Plano ${plan.planId} com ${plan.steps.length} etapas '
              '(status ${plan.status.labelPt}).',
          type: DecisionEvidenceType.status,
          reliability: DecisionEvidenceReliability.high,
          field: 'planStatus',
          value: plan.status.name,
        ),
      );
      for (final step in plan.steps.take(5)) {
        items.add(
          DecisionEvidence(
            id: 'ev-${++i}',
            source: DecisionSourceKind.plan,
            description: 'Etapa "${step.title}" (${step.status.labelPt}).',
            type: DecisionEvidenceType.step,
            reliability: step.blockedReason == null
                ? DecisionEvidenceReliability.medium
                : DecisionEvidenceReliability.low,
            field: step.id,
            value: step.blockedReason ?? step.expectedResult,
          ),
        );
      }
    }

    final draft = input.draft;
    if (draft != null) {
      items.add(
        DecisionEvidence(
          id: 'ev-${++i}',
          source: DecisionSourceKind.draft,
          description:
              'Draft ${draft.type.labelPt} (status ${draft.status.name}).',
          type: DecisionEvidenceType.status,
          reliability: DecisionEvidenceReliability.high,
          field: 'draftType',
          value: draft.type.name,
        ),
      );
      for (final entry in draft.proposedFields.entries.take(5)) {
        items.add(
          DecisionEvidence(
            id: 'ev-${++i}',
            source: DecisionSourceKind.draft,
            description: 'Campo proposto "${entry.key}" presente no Draft.',
            type: DecisionEvidenceType.field,
            reliability: DecisionEvidenceReliability.medium,
            field: entry.key,
            value: entry.value,
          ),
        );
      }
    }

    final ctx = input.context;
    if (ctx != null) {
      items.add(
        DecisionEvidence(
          id: 'ev-${++i}',
          source: DecisionSourceKind.context,
          description:
              'Contexto de sessão ${ctx.sessionId} '
              '(${ctx.status.labelPt}).',
          type: DecisionEvidenceType.status,
          reliability: DecisionEvidenceReliability.medium,
          field: 'contextStatus',
          value: ctx.status.name,
        ),
      );
      for (final entity in ctx.entities.take(5)) {
        items.add(
          DecisionEvidence(
            id: 'ev-${++i}',
            source: DecisionSourceKind.context,
            description: 'Entidade rastreada: ${entity.label}.',
            type: DecisionEvidenceType.reference,
            reliability: DecisionEvidenceReliability.medium,
            field: entity.kind,
            value: entity.id,
          ),
        );
      }
    }

    for (final cap in input.capabilitiesUsed) {
      items.add(
        DecisionEvidence(
          id: 'ev-${++i}',
          source: DecisionSourceKind.capability,
          description: 'Capability utilizada na sessão: $cap.',
          type: DecisionEvidenceType.capability,
          reliability: DecisionEvidenceReliability.low,
          field: 'capability',
          value: cap,
        ),
      );
    }

    return items;
  }

  DecisionConfidence _confidence(
    List<DecisionEvidence> evidence,
    DecisionEngineInput input,
  ) {
    if (evidence.isEmpty) return DecisionConfidence.low;
    final hasGoal = input.goal != null;
    final hasPlan = input.plan != null;
    final hasDraft = input.draft != null;
    final high = evidence
        .where((e) => e.reliability == DecisionEvidenceReliability.high)
        .length;
    if (hasGoal && hasPlan && hasDraft && high >= 3) {
      return DecisionConfidence.veryHigh;
    }
    if (hasGoal && hasPlan && evidence.length >= 4) {
      return DecisionConfidence.high;
    }
    if (hasGoal || hasPlan) return DecisionConfidence.medium;
    return DecisionConfidence.low;
  }

  List<DecisionReason> _reasons(
    DecisionEngineInput input,
    List<DecisionEvidence> evidence,
  ) {
    if (evidence.isEmpty) {
      return const [
        DecisionReason(
          id: 'reason-insufficient',
          statement:
              'Não há evidências disponíveis nos artefatos da sessão '
              'para explicar o plano.',
        ),
      ];
    }
    final reasons = <DecisionReason>[];
    final goal = input.goal;
    if (goal != null) {
      reasons.add(
        DecisionReason(
          id: 'reason-goal',
          statement:
              'O plano deriva do objetivo "${goal.type.labelPt}" '
              'interpretado na conversa.',
          evidenceIds: evidence
              .where((e) => e.source == DecisionSourceKind.goal)
              .map((e) => e.id)
              .toList(),
        ),
      );
    }
    final plan = input.plan;
    if (plan != null) {
      reasons.add(
        DecisionReason(
          id: 'reason-plan',
          statement:
              'O ExecutionPlan organiza ${plan.estimatedActions} ações '
              'estimadas com confirmação '
              '${plan.requiresConfirmation ? "obrigatória" : "opcional"}.',
          evidenceIds: evidence
              .where((e) => e.source == DecisionSourceKind.plan)
              .map((e) => e.id)
              .toList(),
        ),
      );
      final blocked = plan.steps.where((s) => s.status == PlanStatus.blocked);
      if (blocked.isNotEmpty) {
        reasons.add(
          DecisionReason(
            id: 'reason-blocked',
            statement:
                'Existem etapas bloqueadas: '
                '${blocked.map((s) => s.blockedReason ?? s.id).join(", ")}.',
            evidenceIds: evidence
                .where(
                  (e) =>
                      e.type == DecisionEvidenceType.step &&
                      e.reliability == DecisionEvidenceReliability.low,
                )
                .map((e) => e.id)
                .toList(),
          ),
        );
      }
    }
    final draft = input.draft;
    if (draft != null) {
      reasons.add(
        DecisionReason(
          id: 'reason-draft',
          statement:
              'Há um Draft de ${draft.type.labelPt} alinhado ao plano '
              '(confirmação ${draft.confirmationRequired ? "exigida" : "não exigida"}).',
          evidenceIds: evidence
              .where((e) => e.source == DecisionSourceKind.draft)
              .map((e) => e.id)
              .toList(),
        ),
      );
    }
    return reasons;
  }

  List<String> _affectedEntities(DecisionEngineInput input) {
    final entities = <String>[];
    if (input.goal != null) entities.add('goal:${input.goal!.type.name}');
    if (input.plan != null) entities.add('plan:${input.plan!.planId}');
    if (input.draft != null) {
      entities.add('draft:${input.draft!.type.name}');
    }
    final ctx = input.context;
    if (ctx != null) {
      for (final e in ctx.entities) {
        entities.add('${e.kind}:${e.id}');
      }
    }
    return entities;
  }

  List<String> _recommendations(
    DecisionEngineInput input,
    bool insufficient,
    DecisionConfidence confidence,
  ) {
    if (insufficient) {
      return const [
        'Forneça objetivo e plano na sessão antes de explicar a decisão.',
      ];
    }
    final recs = <String>[
      'Revise as evidências listadas antes de confirmar o Draft.',
    ];
    if (confidence.rank <= DecisionConfidence.medium.rank) {
      recs.add('Complemente campos do Draft para elevar a confiança.');
    }
    if (input.plan?.requiresConfirmation == true) {
      recs.add('Confirmação do usuário permanece obrigatória (Safe Action).');
    }
    return recs;
  }

  String _headline(DecisionEngineInput input, bool insufficient) {
    if (insufficient) {
      return 'Explicação indisponível: sem evidências nos artefatos.';
    }
    final goalLabel = input.goal?.type.labelPt ?? input.plan?.goalType.labelPt;
    if (goalLabel != null) {
      return 'Plano proposto para $goalLabel com base nos artefatos da sessão.';
    }
    return 'Plano proposto com base nos artefatos disponíveis da sessão.';
  }
}
