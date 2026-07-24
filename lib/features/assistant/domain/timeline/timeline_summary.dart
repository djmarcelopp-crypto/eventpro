/// CP-4 — human-readable operational timeline summary.
class TimelineSummary {
  const TimelineSummary({
    required this.lastActivity,
    required this.stepCount,
    required this.pendingItems,
    required this.lastDecision,
    required this.lastConfirmation,
    this.correlationId,
    this.entryCount = 0,
  });

  final String lastActivity;
  final int stepCount;
  final List<String> pendingItems;
  final String lastDecision;
  final String lastConfirmation;
  final String? correlationId;
  final int entryCount;

  Map<String, Object?> toDeterministicMap() => {
    'lastActivity': lastActivity,
    'stepCount': stepCount,
    'pendingItems': pendingItems,
    'lastDecision': lastDecision,
    'lastConfirmation': lastConfirmation,
    'correlationId': correlationId,
    'entryCount': entryCount,
    'executes': false,
    'persists': false,
  };
}
