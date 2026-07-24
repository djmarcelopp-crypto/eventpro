/// FEATURE-009 — single executive summary for the Decision Center.
class ExecutiveSummary {
  const ExecutiveSummary({
    required this.text,
    required this.activeEventsCount,
    required this.attentionCount,
    required this.readyForSetupCount,
    required this.criticalRiskCount,
    this.topPriorityLabel,
  });

  final String text;
  final int activeEventsCount;
  final int attentionCount;
  final int readyForSetupCount;
  final int criticalRiskCount;
  final String? topPriorityLabel;

  Map<String, Object?> toDeterministicMap() => {
    'text': text,
    'activeEventsCount': activeEventsCount,
    'attentionCount': attentionCount,
    'readyForSetupCount': readyForSetupCount,
    'criticalRiskCount': criticalRiskCount,
    'topPriorityLabel': topPriorityLabel,
  };
}
