/// FEATURE-009 — impact levels for executive priorities/risks.
enum ExecutiveImpact { critical, high, medium, low }

extension ExecutiveImpactLabel on ExecutiveImpact {
  String get labelPt => switch (this) {
    ExecutiveImpact.critical => 'CRITICAL',
    ExecutiveImpact.high => 'HIGH',
    ExecutiveImpact.medium => 'MEDIUM',
    ExecutiveImpact.low => 'LOW',
  };

  int get rank => index; // critical = 0 first
}
