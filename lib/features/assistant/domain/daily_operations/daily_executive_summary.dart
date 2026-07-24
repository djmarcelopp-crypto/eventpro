/// FEATURE-006 — short executive summary for the day.
class DailyExecutiveSummary {
  const DailyExecutiveSummary({
    required this.text,
    required this.activeEventsCount,
    required this.attentionCount,
    required this.criticalRiskCount,
    this.topPriorityLabel,
  });

  final String text;
  final int activeEventsCount;
  final int attentionCount;
  final int criticalRiskCount;
  final String? topPriorityLabel;

  Map<String, Object?> toDeterministicMap() => {
    'text': text,
    'activeEventsCount': activeEventsCount,
    'attentionCount': attentionCount,
    'criticalRiskCount': criticalRiskCount,
    'topPriorityLabel': topPriorityLabel,
  };
}
