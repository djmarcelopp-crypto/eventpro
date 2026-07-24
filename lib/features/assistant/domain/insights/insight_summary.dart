/// CP-7 — human-readable operational insight summary.
class InsightSummary {
  const InsightSummary({
    required this.activeCount,
    required this.warningCount,
    required this.criticalCount,
    required this.dismissedCount,
    required this.lastUpdatedLabel,
  });

  final int activeCount;
  final int warningCount;
  final int criticalCount;
  final int dismissedCount;
  final String lastUpdatedLabel;

  Map<String, Object?> toDeterministicMap() => {
    'active': activeCount,
    'warnings': warningCount,
    'critical': criticalCount,
    'dismissed': dismissedCount,
    'lastUpdated': lastUpdatedLabel,
    'executes': false,
    'persists': false,
  };
}
