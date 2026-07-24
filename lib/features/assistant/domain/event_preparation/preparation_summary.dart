/// FEATURE-008 — short textual summary of preparation readiness.
class PreparationSummary {
  const PreparationSummary({
    required this.text,
    required this.readinessPercent,
    this.topIssue,
    this.topRecommendation,
  });

  final String text;
  final int readinessPercent;
  final String? topIssue;
  final String? topRecommendation;

  Map<String, Object?> toDeterministicMap() => {
    'text': text,
    'readinessPercent': readinessPercent,
    'topIssue': topIssue,
    'topRecommendation': topRecommendation,
  };
}
