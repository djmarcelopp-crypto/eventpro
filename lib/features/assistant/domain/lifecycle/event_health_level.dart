/// FEATURE-005 — overall event health.
enum EventHealthLevel { excellent, good, attention, warning, critical }

extension EventHealthLevelLabel on EventHealthLevel {
  String get labelPt => switch (this) {
    EventHealthLevel.excellent => 'EXCELLENT',
    EventHealthLevel.good => 'GOOD',
    EventHealthLevel.attention => 'ATTENTION',
    EventHealthLevel.warning => 'WARNING',
    EventHealthLevel.critical => 'CRITICAL',
  };
}
