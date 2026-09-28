/// PLAY Agenda action tools — the mutation surface of the DJ PRO AI.
///
/// A mutation is never a single call. It is a staged flow, and the DJ may only
/// report success after the ERP confirms it really happened:
///
///   INTENT → VALIDATION → CONFLICT CHECK → USER CONFIRMATION → EXECUTION
///          → REAL SUCCESS CONFIRMATION
library;

enum PlayAgendaActionId {
  createEvent,
  editEvent,
  cancelEvent;

  String get wireName => switch (this) {
    PlayAgendaActionId.createEvent => 'createEvent',
    PlayAgendaActionId.editEvent => 'editEvent',
    PlayAgendaActionId.cancelEvent => 'cancelEvent',
  };

  bool get isDestructive => this == PlayAgendaActionId.cancelEvent;

  Map<String, Object?> toDeterministicMap() => {
    'action': wireName,
    'destructive': isDestructive,
    'mutatesErp': true,
  };
}

/// Where the staged flow currently is.
enum PlayAgendaActionState {
  /// Required fields are missing or inconsistent. Nothing was checked yet.
  invalid,

  /// The requested slot collides with something already in the agenda.
  conflict,

  /// Everything checked out; waiting for the user to confirm.
  awaitingConfirmation,

  /// The user confirmed and the write is in flight.
  executing,

  /// The ERP confirmed the write.
  executed,

  /// The write was attempted and failed. Never reported as success.
  failed,
}
