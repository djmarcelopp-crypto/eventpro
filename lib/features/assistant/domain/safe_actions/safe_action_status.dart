/// INT-028 — orchestration lifecycle (never implies ERP mutation / execute).
enum SafeActionRequestStatus {
  waitingConfirmation,
  readyForExecution,
  approved,
  rejected,
  expired,
}

extension SafeActionRequestStatusLabel on SafeActionRequestStatus {
  String get labelPt => switch (this) {
    SafeActionRequestStatus.waitingConfirmation => 'WAITING_CONFIRMATION',
    SafeActionRequestStatus.readyForExecution => 'READY_FOR_EXECUTION',
    SafeActionRequestStatus.approved => 'APPROVED',
    SafeActionRequestStatus.rejected => 'REJECTED',
    SafeActionRequestStatus.expired => 'EXPIRED',
  };
}

/// High-level validation outcome for orchestration (not execution).
enum SafeActionValidationSeverity { ok, warning, error }

extension SafeActionValidationSeverityLabel on SafeActionValidationSeverity {
  String get labelPt => switch (this) {
    SafeActionValidationSeverity.ok => 'OK',
    SafeActionValidationSeverity.warning => 'WARNING',
    SafeActionValidationSeverity.error => 'ERROR',
  };
}
