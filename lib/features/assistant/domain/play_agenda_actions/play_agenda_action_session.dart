import '../../utils/assistant_text_normalizer.dart';
import 'play_agenda_action_field_extractor.dart';
import 'play_agenda_action_id.dart';
import 'play_agenda_action_intent_resolver.dart';
import 'play_agenda_action_request.dart';
import 'play_agenda_action_slot.dart';
import 'play_agenda_event_summary.dart';

/// CAMADA 2 — the in-progress Agenda mutation of the active conversation.
///
/// Holds the *partial* data the user already gave plus the phase of the flow.
/// It exists so a multi-turn creation never restarts: the missing field is
/// asked, the answer is merged, and the event is only executed after an
/// explicit confirmation. Session-only, never persisted on its own.
class PlayAgendaActionSession {
  const PlayAgendaActionSession({
    this.kind = PlayAgendaActionKind.createEvent,
    this.title,
    this.day,
    this.startMinutes,
    this.endMinutes,
    this.guestCount,
    this.clientName,
    this.venue,
    this.notes,
    this.awaitingConfirmation = false,
  });

  final PlayAgendaActionKind kind;
  final String? title;
  final DateTime? day;
  final int? startMinutes;
  final int? endMinutes;
  final int? guestCount;
  final String? clientName;
  final String? venue;
  final String? notes;

  /// True once the DJ presented the event and asked "Confirma?".
  final bool awaitingConfirmation;

  DateTime? get start => _combine(startMinutes);
  DateTime? get end => _combine(endMinutes);

  bool get isComplete =>
      (title ?? '').trim().isNotEmpty &&
      day != null &&
      startMinutes != null &&
      endMinutes != null;

  /// The single field still missing, in the order the DJ asks for it.
  String? get nextQuestion {
    switch (pendingSlot) {
      case PlayAgendaActionSlot.title:
        return 'Claro. Qual será o nome do evento?';
      case PlayAgendaActionSlot.day:
        return 'Para qual dia? Pode dizer a data completa, por exemplo 10/10/2026.';
      case PlayAgendaActionSlot.start:
        return 'Qual o horário de início?';
      case PlayAgendaActionSlot.end:
        return 'E o horário de término?';
      case null:
        return null;
    }
  }

  /// Which field the DJ is asking for right now. A bare value in the next turn
  /// (a single time, for instance) belongs to this field — that is what keeps
  /// an answer to "E o horário de término?" from overwriting the start.
  PlayAgendaActionSlot? get pendingSlot {
    if ((title ?? '').trim().isEmpty) return PlayAgendaActionSlot.title;
    if (day == null) return PlayAgendaActionSlot.day;
    if (startMinutes == null) return PlayAgendaActionSlot.start;
    if (endMinutes == null) return PlayAgendaActionSlot.end;
    return null;
  }

  /// Merges a new turn into the partial data. A value the user just said always
  /// wins, so "não, às 19h" corrects the previous time.
  PlayAgendaActionSession merge(PlayAgendaActionFields fields) {
    return PlayAgendaActionSession(
      kind: kind,
      title: fields.title ?? title,
      day: fields.day ?? day,
      startMinutes: fields.startMinutes ?? startMinutes,
      endMinutes: fields.endMinutes ?? endMinutes,
      guestCount: fields.guestCount ?? guestCount,
      clientName: fields.clientName ?? clientName,
      venue: fields.venue ?? venue,
      notes: fields.notes ?? notes,
      // New information invalidates a previous confirmation: the user must
      // confirm what will really be written.
      awaitingConfirmation: false,
    );
  }

  PlayAgendaActionSession withAwaitingConfirmation(bool value) {
    return PlayAgendaActionSession(
      kind: kind,
      title: title,
      day: day,
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      guestCount: guestCount,
      clientName: clientName,
      venue: venue,
      notes: notes,
      awaitingConfirmation: value,
    );
  }

  /// Drops the end time so an inconsistent window ("das 20h às 18h") is asked
  /// again instead of being written.
  PlayAgendaActionSession withoutEnd() => PlayAgendaActionSession(
    kind: kind,
    title: title,
    day: day,
    startMinutes: startMinutes,
    guestCount: guestCount,
    clientName: clientName,
    venue: venue,
    notes: notes,
  );

  PlayAgendaActionRequest toRequest() => PlayAgendaActionRequest(
    actionId: PlayAgendaActionId.createEvent,
    title: title,
    start: start,
    end: end,
    venue: venue,
    notes: composedNotes,
  );

  /// Extra information the Agenda has no column for (local, convidados,
  /// cliente) travels inside the existing Observações field — never in a new
  /// field, never in a new persistence mechanism.
  String? get composedNotes {
    final parts = <String>[];
    final free = notes?.trim();
    if (free != null && free.isNotEmpty) parts.add(free);
    final local = venue?.trim();
    if (local != null && local.isNotEmpty) parts.add('Local: $local');
    if (guestCount != null) parts.add('$guestCount convidados');
    final client = clientName?.trim();
    if (client != null && client.isNotEmpty) parts.add('Cliente: $client');
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  /// Human description of exactly what would be created — produced by the same
  /// renderer used after the write, never by a second phrasing written here.
  /// Never a statement that something was created.
  String describe() => PlayAgendaEventSummary.descriptionFromMinutes(
    title: title,
    day: day,
    startMinutes: startMinutes,
    endMinutes: endMinutes,
    venue: venue,
  );

  DateTime? _combine(int? minutes) {
    final base = day;
    if (base == null || minutes == null) return null;
    return DateTime(base.year, base.month, base.day).add(
      Duration(minutes: minutes),
    );
  }

  /// Deterministic affirmation detection for the pending confirmation.
  ///
  /// Accepts the raw text as well as an already folded one.
  static bool isAffirmation(String text) {
    return RegExp(
      r'\b(sim|pode sim|pode|ok|okay|claro|confirmo|confirmado|isso|exato|'
      r'isso mesmo|manda ver|vai em frente|faz|faca|feito)\b',
      caseSensitive: false,
    ).hasMatch(AssistantTextNormalizer.fold(text));
  }

  /// Deterministic denial detection for the pending confirmation.
  ///
  /// Accepts the raw text as well as an already folded one.
  static bool isDenial(String text) {
    return RegExp(
      r'\b(nao|dispensa|dispense|nada disso|deixa para la|deixa pra la|'
      r'nao precisa|nao quero|cancela|cancelar|aborta|deixa quieto)\b',
      caseSensitive: false,
    ).hasMatch(AssistantTextNormalizer.fold(text));
  }

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'hasTitle': (title ?? '').trim().isNotEmpty,
    'hasDay': day != null,
    'hasStart': startMinutes != null,
    'hasEnd': endMinutes != null,
    'hasGuestCount': guestCount != null,
    'hasClient': (clientName ?? '').trim().isNotEmpty,
    'hasVenue': (venue ?? '').trim().isNotEmpty,
    'awaitingConfirmation': awaitingConfirmation,
    'complete': isComplete,
    'persists': false,
    'altersErp': false,
  };
}
