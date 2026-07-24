/// FEATURE-002 — standardized confidence (never claims certainty for inferences).
enum MultimodalConfidenceLevel { veryLow, low, medium, high, veryHigh }

extension MultimodalConfidenceLevelLabel on MultimodalConfidenceLevel {
  String get labelPt => switch (this) {
    MultimodalConfidenceLevel.veryLow => 'VERY_LOW',
    MultimodalConfidenceLevel.low => 'LOW',
    MultimodalConfidenceLevel.medium => 'MEDIUM',
    MultimodalConfidenceLevel.high => 'HIGH',
    MultimodalConfidenceLevel.veryHigh => 'VERY_HIGH',
  };
}

class MultimodalConfidence {
  MultimodalConfidence({
    required double score,
    required this.basis,
    MultimodalConfidenceLevel? level,
  }) : score = _clamp(score),
       level = level ?? levelFor(_clamp(score));

  final double score;
  final MultimodalConfidenceLevel level;
  final String basis;

  static double _clamp(double v) {
    if (v < 0) return 0;
    if (v > 1) return 1;
    return v;
  }

  static MultimodalConfidenceLevel levelFor(double score) {
    if (score < 0.2) return MultimodalConfidenceLevel.veryLow;
    if (score < 0.4) return MultimodalConfidenceLevel.low;
    if (score < 0.6) return MultimodalConfidenceLevel.medium;
    if (score < 0.85) return MultimodalConfidenceLevel.high;
    return MultimodalConfidenceLevel.veryHigh;
  }

  /// Explicit user-provided text may be high, but never claims absolute certainty.
  factory MultimodalConfidence.explicitUser({required String basis}) =>
      MultimodalConfidence(score: 0.82, basis: basis);

  /// Detected/inferred content must remain uncertain (never maximum).
  factory MultimodalConfidence.inferred({
    required String basis,
    double score = 0.55,
  }) {
    final capped = score > 0.79 ? 0.79 : score;
    return MultimodalConfidence(score: capped, basis: basis);
  }

  Map<String, Object?> toDeterministicMap() => {
    'score': score,
    'level': level.labelPt,
    'basis': basis,
  };
}
