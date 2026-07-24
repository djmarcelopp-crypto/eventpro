/// CP-7 — human-readable operational recommendation summary.
class RecommendationSummary {
  const RecommendationSummary({
    required this.total,
    required this.criticalCount,
    required this.pendingCount,
    required this.acceptedCount,
    required this.dismissedCount,
    required this.lastRecommendationLabel,
  });

  final int total;
  final int criticalCount;
  final int pendingCount;
  final int acceptedCount;
  final int dismissedCount;
  final String lastRecommendationLabel;

  Map<String, Object?> toDeterministicMap() => {
    'total': total,
    'critical': criticalCount,
    'pending': pendingCount,
    'accepted': acceptedCount,
    'dismissed': dismissedCount,
    'lastRecommendation': lastRecommendationLabel,
    'executes': false,
    'persists': false,
  };
}
