/// CP-6 — human-readable operational memory summary.
class MemorySummary {
  const MemorySummary({
    required this.activeCount,
    required this.highPriorityCount,
    required this.expiredCount,
    required this.workflowRelatedCount,
    required this.lastUpdatedLabel,
    this.workflowId,
  });

  final int activeCount;
  final int highPriorityCount;
  final int expiredCount;
  final int workflowRelatedCount;
  final String lastUpdatedLabel;
  final String? workflowId;

  Map<String, Object?> toDeterministicMap() => {
    'active': activeCount,
    'highPriority': highPriorityCount,
    'expired': expiredCount,
    'workflowRelated': workflowRelatedCount,
    'lastUpdated': lastUpdatedLabel,
    'workflowId': workflowId,
    'executes': false,
    'persists': false,
  };
}
