/// FEATURE-005 — phase / milestone status (never auto-transitions).
enum EventLifecycleStatus {
  notStarted,
  inProgress,
  blocked,
  ready,
  completed,
  cancelled,
}

extension EventLifecycleStatusLabel on EventLifecycleStatus {
  String get labelPt => switch (this) {
    EventLifecycleStatus.notStarted => 'NOT_STARTED',
    EventLifecycleStatus.inProgress => 'IN_PROGRESS',
    EventLifecycleStatus.blocked => 'BLOCKED',
    EventLifecycleStatus.ready => 'READY',
    EventLifecycleStatus.completed => 'COMPLETED',
    EventLifecycleStatus.cancelled => 'CANCELLED',
  };
}
