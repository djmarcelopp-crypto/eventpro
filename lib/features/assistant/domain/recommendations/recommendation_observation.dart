/// CP-9 — operational recommendation observation (never executes).
class RecommendationObservation {
  const RecommendationObservation({
    required this.timestamp,
    required this.generated,
    required this.accepted,
    required this.dismissed,
    required this.expired,
    required this.critical,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int generated;
  final int accepted;
  final int dismissed;
  final int expired;
  final int critical;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'generated': generated,
    'accepted': accepted,
    'dismissed': dismissed,
    'expired': expired,
    'critical': critical,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class RecommendationObserver {
  void record(RecommendationObservation observation);
}

class NoopRecommendationObserver implements RecommendationObserver {
  const NoopRecommendationObserver();

  @override
  void record(RecommendationObservation observation) {}
}

class CollectingRecommendationObserver implements RecommendationObserver {
  CollectingRecommendationObserver();

  final List<RecommendationObservation> records = [];

  @override
  void record(RecommendationObservation observation) {
    records.add(observation);
  }
}
