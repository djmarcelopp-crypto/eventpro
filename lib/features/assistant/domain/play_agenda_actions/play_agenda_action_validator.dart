import 'play_agenda_action_id.dart';
import 'play_agenda_action_request.dart';

/// Pure validation of an agenda mutation intent — stage 2 of the flow.
///
/// Only checks what can be checked without touching the ERP: presence and
/// consistency of the fields. Returns the names of the missing/inconsistent
/// fields so the DJ can ask for exactly what is missing instead of guessing.
abstract class PlayAgendaActionValidator {
  static List<String> validate(PlayAgendaActionRequest request) {
    final missing = <String>[];
    switch (request.actionId) {
      case PlayAgendaActionId.createEvent:
        if (_blank(request.title)) missing.add('title');
        if (request.start == null) missing.add('start');
        if (request.end == null) missing.add('end');
      case PlayAgendaActionId.editEvent:
        if (_blank(request.eventId) && _blank(request.eventReference)) {
          missing.add('eventReference');
        }
      case PlayAgendaActionId.cancelEvent:
        if (_blank(request.eventId) && _blank(request.eventReference)) {
          missing.add('eventReference');
        }
    }

    // An inverted window is never a valid event, whatever the action.
    if (request.hasWindow && !request.end!.isAfter(request.start!)) {
      if (!missing.contains('end')) missing.add('end');
    }
    return List.unmodifiable(missing);
  }

  static bool _blank(String? value) => value == null || value.trim().isEmpty;
}
