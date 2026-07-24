/// INT-031 — operational session lifecycle (in-memory only; never ERP write).
enum SessionState {
  created,
  active,
  waitingConfirmation,
  paused,
  completed,
  cancelled,
  expired,
}

extension SessionStateLabel on SessionState {
  String get labelPt => switch (this) {
    SessionState.created => 'CREATED',
    SessionState.active => 'ACTIVE',
    SessionState.waitingConfirmation => 'WAITING_CONFIRMATION',
    SessionState.paused => 'PAUSED',
    SessionState.completed => 'COMPLETED',
    SessionState.cancelled => 'CANCELLED',
    SessionState.expired => 'EXPIRED',
  };
}
