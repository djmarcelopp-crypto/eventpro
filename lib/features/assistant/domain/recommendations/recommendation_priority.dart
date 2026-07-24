/// INT-033 — recommendation priority.
enum RecommendationPriority { low, normal, high, critical }

extension RecommendationPriorityLabel on RecommendationPriority {
  String get labelPt => switch (this) {
    RecommendationPriority.low => 'LOW',
    RecommendationPriority.normal => 'NORMAL',
    RecommendationPriority.high => 'HIGH',
    RecommendationPriority.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    RecommendationPriority.critical => 4,
    RecommendationPriority.high => 3,
    RecommendationPriority.normal => 2,
    RecommendationPriority.low => 1,
  };
}
