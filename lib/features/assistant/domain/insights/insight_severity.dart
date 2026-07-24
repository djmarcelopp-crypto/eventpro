/// INT-034 — insight severity.
enum InsightSeverity { info, warning, high, critical }

extension InsightSeverityLabel on InsightSeverity {
  String get labelPt => switch (this) {
    InsightSeverity.info => 'INFO',
    InsightSeverity.warning => 'WARNING',
    InsightSeverity.high => 'HIGH',
    InsightSeverity.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    InsightSeverity.critical => 4,
    InsightSeverity.high => 3,
    InsightSeverity.warning => 2,
    InsightSeverity.info => 1,
  };
}
