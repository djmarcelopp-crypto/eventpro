/// INT-027 — plan decision confidence (evidence-derived only).
enum DecisionConfidence { low, medium, high, veryHigh }

extension DecisionConfidenceLabel on DecisionConfidence {
  String get labelPt => switch (this) {
    DecisionConfidence.low => 'LOW',
    DecisionConfidence.medium => 'MEDIUM',
    DecisionConfidence.high => 'HIGH',
    DecisionConfidence.veryHigh => 'VERY_HIGH',
  };

  int get rank => switch (this) {
    DecisionConfidence.veryHigh => 4,
    DecisionConfidence.high => 3,
    DecisionConfidence.medium => 2,
    DecisionConfidence.low => 1,
  };
}
