/// INT-026 — operational conversation context status (ephemeral session only).
enum ContextStatus {
  idle,
  inProgress,
  waitingConfirmation,
  completed,
  cancelled,
}

extension ContextStatusLabel on ContextStatus {
  String get labelPt => switch (this) {
    ContextStatus.idle => 'IDLE',
    ContextStatus.inProgress => 'IN_PROGRESS',
    ContextStatus.waitingConfirmation => 'WAITING_CONFIRMATION',
    ContextStatus.completed => 'COMPLETED',
    ContextStatus.cancelled => 'CANCELLED',
  };
}
