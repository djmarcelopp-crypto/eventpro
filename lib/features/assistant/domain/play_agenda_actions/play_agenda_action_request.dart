import 'play_agenda_action_id.dart';
import 'play_agenda_event_write_port.dart';

/// Normalized intent to change the Agenda. Pure value — holding it performs no
/// write.
class PlayAgendaActionRequest {
  const PlayAgendaActionRequest({
    required this.actionId,
    this.eventId,
    this.eventReference,
    this.title,
    this.start,
    this.end,
    this.venue,
    this.notes,
  });

  final PlayAgendaActionId actionId;

  /// ERP identifier of the target event. Internal only — never rendered.
  final String? eventId;

  /// What the user called the event ("o casamento da Ana"). Used to resolve
  /// [eventId] with a real query and to phrase the confirmation.
  final String? eventReference;

  final String? title;
  final DateTime? start;
  final DateTime? end;
  final String? venue;
  final String? notes;

  bool get hasWindow => start != null && end != null;

  Map<String, Object?> toDeterministicMap() => {
    'action': actionId.wireName,
    'hasEventId': (eventId ?? '').trim().isNotEmpty,
    'hasEventReference': (eventReference ?? '').trim().isNotEmpty,
    'hasTitle': (title ?? '').trim().isNotEmpty,
    'hasWindow': hasWindow,
    'hasVenue': (venue ?? '').trim().isNotEmpty,
    'mutatesErp': false,
  };
}

/// Outcome of the preparation stage. [summary] describes what *would* happen —
/// it is never a statement that something happened.
class PlayAgendaActionPlan {
  const PlayAgendaActionPlan({
    required this.actionId,
    required this.state,
    required this.request,
    this.summary = '',
    this.missingFields = const [],
    this.conflictTitles = const [],
  });

  final PlayAgendaActionId actionId;
  final PlayAgendaActionState state;
  final PlayAgendaActionRequest request;

  /// Human-readable description of the step, in the conditional.
  final String summary;

  /// Field names still required to proceed.
  final List<String> missingFields;

  /// Titles already occupying the requested slot.
  final List<String> conflictTitles;

  bool get requiresConfirmation =>
      state == PlayAgendaActionState.awaitingConfirmation;

  bool get canExecute => state == PlayAgendaActionState.awaitingConfirmation;

  bool get isBlocked =>
      state == PlayAgendaActionState.invalid ||
      state == PlayAgendaActionState.conflict;

  Map<String, Object?> toDeterministicMap() => {
    'action': actionId.wireName,
    'state': state.name,
    'summaryLength': summary.length,
    'missingFields': missingFields,
    'conflictCount': conflictTitles.length,
    'requiresConfirmation': requiresConfirmation,
    'canExecute': canExecute,
    'mutatesErp': false,
  };
}

/// Outcome of the execution stage — the only value allowed to assert success.
class PlayAgendaActionExecutionResult {
  const PlayAgendaActionExecutionResult({
    required this.actionId,
    required this.succeeded,
    this.message = '',
    this.failureReason,
    this.verified,
  });

  const PlayAgendaActionExecutionResult.notAttempted(
    this.actionId, {
    String? reason,
  }) : succeeded = false,
       message = '',
       failureReason = reason,
       verified = null;

  final PlayAgendaActionId actionId;
  final bool succeeded;

  /// Reply text. Only meaningful when [succeeded] is true.
  final String message;

  final String? failureReason;

  /// The record read back from the Agenda after the write. When present it is
  /// what the conversation must describe — never the intent that was prepared.
  final PlayAgendaEventSnapshot? verified;

  Map<String, Object?> toDeterministicMap() => {
    'action': actionId.wireName,
    'succeeded': succeeded,
    'messageLength': message.length,
    'failureReason': failureReason,
    'hasVerified': verified != null,
  };
}
