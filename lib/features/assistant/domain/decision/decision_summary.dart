import 'decision_confidence.dart';

/// Compact human-readable decision summary.
class DecisionSummary {
  const DecisionSummary({
    required this.headline,
    required this.confidenceLabel,
    required this.reasonCount,
    required this.evidenceCount,
    this.insufficientEvidence = false,
  });

  final String headline;
  final String confidenceLabel;
  final int reasonCount;
  final int evidenceCount;
  final bool insufficientEvidence;

  factory DecisionSummary.fromCounts({
    required String headline,
    required DecisionConfidence confidence,
    required int reasonCount,
    required int evidenceCount,
    required bool insufficientEvidence,
  }) {
    return DecisionSummary(
      headline: headline,
      confidenceLabel: confidence.labelPt,
      reasonCount: reasonCount,
      evidenceCount: evidenceCount,
      insufficientEvidence: insufficientEvidence,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'headline': headline,
    'confidence': confidenceLabel,
    'reasonCount': reasonCount,
    'evidenceCount': evidenceCount,
    'insufficientEvidence': insufficientEvidence,
    'invented': false,
    'executes': false,
  };
}
