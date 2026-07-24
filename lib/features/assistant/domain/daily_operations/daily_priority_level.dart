/// FEATURE-006 — daily priority levels (always justified).
enum DailyPriorityLevel { critical, high, medium, low }

extension DailyPriorityLevelLabel on DailyPriorityLevel {
  String get labelPt => switch (this) {
    DailyPriorityLevel.critical => 'CRITICAL',
    DailyPriorityLevel.high => 'HIGH',
    DailyPriorityLevel.medium => 'MEDIUM',
    DailyPriorityLevel.low => 'LOW',
  };
}
