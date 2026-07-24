/// CP-4 — operational workflow lifecycle (never implies ERP mutation).
enum OperationalWorkflowState {
  created,
  inProgress,
  waitingConfirmation,
  blocked,
  completed,
  cancelled,
}

extension OperationalWorkflowStateLabel on OperationalWorkflowState {
  String get labelPt => switch (this) {
    OperationalWorkflowState.created => 'CREATED',
    OperationalWorkflowState.inProgress => 'IN_PROGRESS',
    OperationalWorkflowState.waitingConfirmation => 'WAITING_CONFIRMATION',
    OperationalWorkflowState.blocked => 'BLOCKED',
    OperationalWorkflowState.completed => 'COMPLETED',
    OperationalWorkflowState.cancelled => 'CANCELLED',
  };
}

/// Per-step status within a workflow.
enum OperationalWorkflowStepStatus {
  pending,
  active,
  waitingConfirmation,
  blocked,
  completed,
  cancelled,
}

extension OperationalWorkflowStepStatusLabel on OperationalWorkflowStepStatus {
  String get labelPt => switch (this) {
    OperationalWorkflowStepStatus.pending => 'PENDING',
    OperationalWorkflowStepStatus.active => 'ACTIVE',
    OperationalWorkflowStepStatus.waitingConfirmation => 'WAITING_CONFIRMATION',
    OperationalWorkflowStepStatus.blocked => 'BLOCKED',
    OperationalWorkflowStepStatus.completed => 'COMPLETED',
    OperationalWorkflowStepStatus.cancelled => 'CANCELLED',
  };
}
