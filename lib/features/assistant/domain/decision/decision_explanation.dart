import 'decision_confidence.dart';
import 'decision_evidence.dart';
import 'decision_reason.dart';
import 'decision_summary.dart';

/// CP-3 — auditable explanation of how a plan was proposed.
class DecisionExplanation {
  const DecisionExplanation({
    required this.id,
    required this.summary,
    required this.reasoning,
    required this.evidence,
    required this.confidence,
    required this.affectedEntities,
    required this.recommendations,
    required this.generatedAt,
    this.planId,
    this.goalId,
    this.draftId,
    this.insufficientEvidence = false,
  });

  final String id;
  final DecisionSummary summary;
  final List<DecisionReason> reasoning;
  final List<DecisionEvidence> evidence;
  final DecisionConfidence confidence;
  final List<String> affectedEntities;
  final List<String> recommendations;
  final DateTime generatedAt;
  final String? planId;
  final String? goalId;
  final String? draftId;
  final bool insufficientEvidence;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'summary': summary.toDeterministicMap(),
    'reasoning': reasoning.map((r) => r.toDeterministicMap()).toList(),
    'evidence': evidence.map((e) => e.toDeterministicMap()).toList(),
    'confidence': confidence.labelPt,
    'affectedEntities': affectedEntities,
    'recommendations': recommendations,
    'planId': planId,
    'goalId': goalId,
    'draftId': draftId,
    'insufficientEvidence': insufficientEvidence,
    'invented': false,
    'executes': false,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
  };
}
