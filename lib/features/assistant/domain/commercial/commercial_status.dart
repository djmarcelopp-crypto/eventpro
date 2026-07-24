/// FEATURE-001 — commercial opportunity level / situation status.
enum CommercialStatus { low, medium, high, critical }

extension CommercialStatusLabel on CommercialStatus {
  String get labelPt => switch (this) {
    CommercialStatus.low => 'LOW',
    CommercialStatus.medium => 'MEDIUM',
    CommercialStatus.high => 'HIGH',
    CommercialStatus.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    CommercialStatus.critical => 4,
    CommercialStatus.high => 3,
    CommercialStatus.medium => 2,
    CommercialStatus.low => 1,
  };
}

/// Risk severity for commercial risks.
enum CommercialRiskSeverity { info, warning, high, critical }

extension CommercialRiskSeverityLabel on CommercialRiskSeverity {
  String get labelPt => switch (this) {
    CommercialRiskSeverity.info => 'INFO',
    CommercialRiskSeverity.warning => 'WARNING',
    CommercialRiskSeverity.high => 'HIGH',
    CommercialRiskSeverity.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    CommercialRiskSeverity.critical => 4,
    CommercialRiskSeverity.high => 3,
    CommercialRiskSeverity.warning => 2,
    CommercialRiskSeverity.info => 1,
  };
}
