/// CAMADA 2 — real write surface of the DJ PRO AI for the Agenda domain.
///
/// The DJ may only report "evento criado" after an implementation of this port
/// confirms the record was really persisted. There is no second persistence
/// mechanism: the production implementation reuses the exact creation flow the
/// Agenda screen uses (`AgendaBlocksNotifier.addBlock`).
library;

/// Outcome of a real agenda event write.
///
/// [succeeded] is the only field allowed to justify a success sentence in the
/// conversation. Everything else is a failure that must be reported as such.
class PlayAgendaEventWriteResult {
  const PlayAgendaEventWriteResult({
    required this.succeeded,
    this.eventId,
    this.failureReason,
    this.verified,
  });

  const PlayAgendaEventWriteResult.failed(String reason)
    : succeeded = false,
      eventId = null,
      failureReason = reason,
      verified = null;

  final bool succeeded;

  /// Real identifier of the created record (internal — never rendered).
  final String? eventId;

  /// Why nothing was written. Never rendered as a success.
  final String? failureReason;

  /// What the read-back really found in the persistence. Present only when
  /// [succeeded] is true, and the only source allowed to describe the created
  /// event afterwards.
  final PlayAgendaEventSnapshot? verified;

  Map<String, Object?> toDeterministicMap() => {
    'succeeded': succeeded,
    'hasEventId': (eventId ?? '').trim().isNotEmpty,
    'failureReason': failureReason,
    'hasVerified': verified != null,
    'mutatesErp': true,
  };
}

/// The event as it really is in the Agenda after the write (read back from the
/// same persistence that received it).
class PlayAgendaEventSnapshot {
  const PlayAgendaEventSnapshot({
    required this.title,
    required this.start,
    required this.end,
    this.notes,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final String? notes;

  Map<String, Object?> toDeterministicMap() => {
    'titleLength': title.length,
    'startMinutes': start.hour * 60 + start.minute,
    'endMinutes': end.hour * 60 + end.minute,
    'hasNotes': (notes ?? '').trim().isNotEmpty,
  };
}

/// Real write port for the Agenda module.
abstract class PlayAgendaEventWritePort {
  /// Persists a new agenda event through the app's real creation flow and only
  /// reports success after reading the record back from the same persistence.
  Future<PlayAgendaEventWriteResult> createEvent({
    required String title,
    required DateTime start,
    required DateTime end,
    String? notes,
  });
}
