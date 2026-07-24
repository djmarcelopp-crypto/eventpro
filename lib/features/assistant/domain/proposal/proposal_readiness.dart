import 'proposal_stage.dart';

/// FEATURE-004 — readiness score 0–100 (never invents missing data).
class ProposalReadiness {
  const ProposalReadiness({
    required this.score,
    required this.stage,
    required this.basis,
    required this.calculatedAt,
  });

  final int score;
  final ProposalStage stage;
  final List<String> basis;
  final DateTime calculatedAt;

  bool get isHigh => score >= 75;
  bool get isLow => score < 40;

  Map<String, Object?> toDeterministicMap() => {
    'score': score,
    'stage': stage.labelPt,
    'basis': basis,
    'calculatedAt': calculatedAt.toUtc().toIso8601String(),
    'isHigh': isHigh,
    'isLow': isLow,
  };
}
