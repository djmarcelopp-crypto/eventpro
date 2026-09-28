import '../../../../core/formatting/brazilian_date_format.dart';
import '../../utils/assistant_text_normalizer.dart';

/// CAMADA 2 — the single renderer of "what will be written" / "what was".
///
/// Both the pre-confirmation preview and the post-execution report are produced
/// here, from the same data that goes to the Agenda. The conversation layer
/// never composes this sentence by hand, so the summary can never describe a
/// payload different from the one that is really persisted.
abstract class PlayAgendaEventSummary {
  /// `'Reunião com Daniella' em 28/09/2026, das 08:00 às 09:30, no Escritório`
  static String description({
    String? title,
    DateTime? day,
    DateTime? start,
    DateTime? end,
    String? venue,
  }) {
    return descriptionFromMinutes(
      title: title,
      day: start != null ? DateTime(start.year, start.month, start.day) : day,
      startMinutes: start == null ? null : start.hour * 60 + start.minute,
      endMinutes: end == null ? null : end.hour * 60 + end.minute,
      venue: venue,
    );
  }

  /// Same sentence for callers that hold the clock as minutes from midnight
  /// (the multi-turn session, before a day is known).
  static String descriptionFromMinutes({
    String? title,
    DateTime? day,
    int? startMinutes,
    int? endMinutes,
    String? venue,
  }) {
    final name = title?.trim();
    final clauses = <String>[];

    if (day != null) {
      clauses.add('em ${BrazilianDateFormat.format(day)}');
    }
    if (startMinutes != null && endMinutes != null) {
      clauses.add('das ${_hhmm(startMinutes)} às ${_hhmm(endMinutes)}');
    } else if (startMinutes != null) {
      clauses.add('a partir das ${_hhmm(startMinutes)}');
    }
    final local = venue?.trim();
    if (local != null && local.isNotEmpty) {
      clauses.add('${_venuePreposition(local)} $local');
    }

    final buffer = StringBuffer()
      ..write(name == null || name.isEmpty ? 'esse evento' : "'$name'");
    if (clauses.isNotEmpty) buffer.write(' ${clauses.join(', ')}');
    return buffer.toString();
  }

  /// The conditional sentence asked right before writing. Never a statement
  /// that something was created.
  static String confirmation({
    String? title,
    DateTime? day,
    DateTime? start,
    DateTime? end,
    String? venue,
  }) {
    final body = description(
      title: title,
      day: day,
      start: start,
      end: end,
      venue: venue,
    );
    return 'Posso criar $body. Posso gravar?';
  }

  static String _hhmm(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Presentation only: the article used in the sentence. The stored data is
  /// always the plain venue the user informed.
  static const Map<String, String> _venueArticles = {
    'escritorio': 'no',
    'salao': 'no',
    'estudio': 'no',
    'galpao': 'no',
    'sitio': 'no',
    'rancho': 'no',
    'clube': 'no',
    'buffet': 'no',
    'bar': 'no',
    'restaurante': 'no',
    'hotel': 'no',
    'teatro': 'no',
    'auditorio': 'no',
    'museu': 'no',
    'parque': 'no',
    'shopping': 'no',
    'centro': 'no',
    'condominio': 'no',
    'camping': 'no',
    'casa': 'na',
    'chacara': 'na',
    'fazenda': 'na',
    'quadra': 'na',
    'igreja': 'na',
    'praia': 'na',
    'escola': 'na',
    'arena': 'na',
    'boate': 'na',
    'loja': 'na',
    'vila': 'na',
    'granja': 'na',
    'pousada': 'na',
    'capela': 'na',
    'sede': 'na',
    'associacao': 'na',
    'churrascaria': 'na',
    'pizzaria': 'na',
  };

  static String _venuePreposition(String venue) {
    final first = AssistantTextNormalizer.fold(venue)
        .split(RegExp(r'\s+'))
        .first
        .replaceAll(RegExp(r'[^a-z]'), '');
    return _venueArticles[first] ?? 'em';
  }
}
