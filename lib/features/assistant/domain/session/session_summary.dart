/// CP-6 — human-readable operational session summary.
class SessionSummary {
  const SessionSummary({
    required this.sessionDurationLabel,
    required this.currentWorkflowLabel,
    required this.lastActivityLabel,
    required this.pendingItems,
    required this.nextStepLabel,
    required this.eventCount,
    this.sessionId,
    this.stateLabel,
  });

  final String sessionDurationLabel;
  final String currentWorkflowLabel;
  final String lastActivityLabel;
  final List<String> pendingItems;
  final String nextStepLabel;
  final int eventCount;
  final String? sessionId;
  final String? stateLabel;

  Map<String, Object?> toDeterministicMap() => {
    'sessionDuration': sessionDurationLabel,
    'currentWorkflow': currentWorkflowLabel,
    'lastActivity': lastActivityLabel,
    'pendingItems': pendingItems,
    'nextStep': nextStepLabel,
    'eventCount': eventCount,
    'sessionId': sessionId,
    'state': stateLabel,
    'executes': false,
    'persists': false,
  };
}
