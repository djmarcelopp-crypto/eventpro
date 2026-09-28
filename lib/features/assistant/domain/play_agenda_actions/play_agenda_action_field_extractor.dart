import '../../parsers/guest_count_extractor.dart';
import '../../utils/assistant_text_normalizer.dart';
import '../play_date_resolution/play_date_resolution.dart';
import 'play_agenda_action_intent_resolver.dart';
import 'play_agenda_action_slot.dart';

/// Structured fields extracted from one user turn about an Agenda event.
///
/// Deliberately partial: a field stays null when the user did not say it. The
/// multi-turn conversation fills the gaps one at a time, and nothing is ever
/// invented to complete an event.
class PlayAgendaActionFields {
  const PlayAgendaActionFields({
    this.title,
    this.day,
    this.startMinutes,
    this.endMinutes,
    this.guestCount,
    this.clientName,
    this.venue,
    this.notes,
  });

  final String? title;

  /// Civil day (date-only, local) the event happens on.
  final DateTime? day;

  /// Minutes from midnight — kept apart from [day] so a turn that only brings
  /// the date can be merged with an earlier turn that only brought the time.
  final int? startMinutes;
  final int? endMinutes;

  final int? guestCount;
  final String? clientName;
  final String? venue;

  /// Free observations ("obs: levar gerador").
  final String? notes;

  bool get isEmpty =>
      title == null &&
      day == null &&
      startMinutes == null &&
      endMinutes == null &&
      guestCount == null &&
      clientName == null &&
      venue == null &&
      (notes == null || notes!.trim().isEmpty);

  Map<String, Object?> toDeterministicMap() => {
    'hasTitle': (title ?? '').trim().isNotEmpty,
    'hasDay': day != null,
    'hasStart': startMinutes != null,
    'hasEnd': endMinutes != null,
    'hasGuestCount': guestCount != null,
    'hasClient': (clientName ?? '').trim().isNotEmpty,
    'hasVenue': (venue ?? '').trim().isNotEmpty,
    'hasNotes': (notes ?? '').trim().isNotEmpty,
    'persists': false,
    'altersErp': false,
  };
}

/// Deterministic field extraction for the Agenda mutation flow.
///
/// Reuses the app's existing deterministic parsers instead of re-implementing
/// them: [LocalPlayDateResolver]/`DateExtractor` for dates, [GuestCountExtractor]
/// for audience size, [PlayAgendaActionIntentResolver] for the verb lexicon.
/// Pure and injectable — never touches the ERP.
class PlayAgendaActionFieldExtractor {
  PlayAgendaActionFieldExtractor({DateTime Function()? clock})
    : _dateResolver = LocalPlayDateResolver(clock: clock);

  final LocalPlayDateResolver _dateResolver;

  static final RegExp _explicitDay = RegExp(
    r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})\b',
  );

  /// Same clock-time grammar the read side uses ("18h", "20:30", "às 20h"),
  /// but strict about what the user really said: minutes after `:` are
  /// mandatory, and a trailing digit that is not part of them invalidates the
  /// match — a truncated "9:3" is asked again instead of being completed to
  /// "09:00". Group 2 is the separator, group 3 the minutes.
  static final RegExp _time = RegExp(
    r'(\d{1,2})\s*(h(?:oras?)?|:)\s*(\d{2})?(?!\d)',
  );

  static final RegExp _placedInAgenda = RegExp(
    r'(?:colocar|coloque|coloca|colocando|incluir|inclua|inclui|adicionar|'
    r'adicione|adiciona|inserir|insira|insere|botar|bota|poe|por)\s+'
    r'(?:o|a|os|as|um|uma)?\s*(.+?)\s+na\s+agenda\b',
    caseSensitive: false,
  );

  /// "cliente Ana Souza" — shared by the extraction and by the title cleaner.
  static final RegExp _clientLabel = RegExp(
    r'\bcliente\s+([a-zà-ÿ][a-zà-ÿ ]{0,40})',
    caseSensitive: false,
  );

  /// Words that end a client name (function words, other labels, audience).
  static const Set<String> _nameStops = {
    'para',
    'pra',
    'no',
    'na',
    'nos',
    'nas',
    'as',
    'ao',
    'aos',
    'dia',
    'de',
    'do',
    'da',
    'dos',
    'das',
    'em',
    'e',
    'com',
    'sem',
    'ate',
    'entre',
    'local',
    'venue',
    'obs',
    'observacao',
    'observacoes',
    'cliente',
    'pessoas',
    'convidados',
    'convidado',
  };

  static const Set<String> _titleStopwords = {
    'quero',
    'queria',
    'gostaria',
    'preciso',
    'precisa',
    'poderia',
    'consegue',
    'conseguir',
    'favor',
    'por',
    'para',
    'pra',
    'que',
    'me',
    'um',
    'uma',
    'o',
    'a',
    'os',
    'as',
    'no',
    'na',
    'nos',
    'nas',
    'em',
    'do',
    'da',
    'dos',
    'das',
    'com',
    'sem',
    'e',
    'ao',
    'aos',
    'isso',
    'esse',
    'essa',
    'este',
    'esta',
    'novo',
    'nova',
    'dia',
    'de',
    'meu',
    'minha',
    'nosso',
    'nossa',
    'tambem',
    'cliente',
    'clientes',
    'pessoas',
    'convidados',
    'convidado',
    'local',
    'hora',
    'horas',
    'horario',
    'agenda',
    // CAMADA 2 — palavras que só existem em expressões de janela de horário.
    // Sem isto, "até 23h" viraria o título do evento na virada seguinte.
    'ate',
    'antes',
    'entre',
    'partir',
    'meia',
    'meio',
    'hs',
    'hrs',
    'h',
    'min',
    'minuto',
    'minutos',
    'periodo',
    'duracao',
    'inicio',
    'termino',
    'comeco',
    'fim',
    'comeca',
    'termina',
    'acaba',
    'ai',
    'la',
    // Conversa solta e palavras numéricas nunca são nome de evento.
    'mais',
    'menos',
    'tudo',
    'bem',
    'como',
    'estao',
    'estou',
    'oi',
    'ola',
    'bom',
    'boa',
    'tarde',
    'noite',
    'manha',
    'ok',
    'obrigado',
    'obrigada',
    'valeu',
    'entao',
    'ou',
    'mas',
    'pro',
    'num',
    'numa',
    'tipo',
    'coisa',
    'ser',
    'sao',
    'foi',
    'vai',
    'vou',
    'so',
    'apenas',
    'acho',
    'talvez',
    'agora',
    'dois',
    'duas',
    'tres',
    'quatro',
    'cinco',
    'seis',
    'sete',
    'oito',
    'nove',
    'dez',
  };

  static const Set<String> _dayWords = {
    'amanha',
    'hoje',
    'ontem',
    'depois',
    'semana',
    'mes',
    'meses',
    'segunda',
    'terca',
    'quarta',
    'quinta',
    'sexta',
    'sabado',
    'domingo',
    'janeiro',
    'fevereiro',
    'marco',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  };

  PlayAgendaActionFields extract(
    String sourceText, {
    PlayAgendaActionSlot? answering,
  }) {
    final folded = AssistantTextNormalizer.fold(sourceText).trim();
    if (folded.isEmpty) return const PlayAgendaActionFields();

    final window = _extractWindow(folded, answering: answering);
    final clientName = _extractClientName(folded);
    final titleSource = _titleSource(sourceText, clientName);
    return PlayAgendaActionFields(
      title: _extractTitle(titleSource, clientName),
      day: _extractDay(folded),
      startMinutes: window.startMinutes,
      endMinutes: window.endMinutes,
      guestCount: _extractGuestCount(sourceText),
      clientName: clientName,
      venue: _cleanVenue(_extractLabeled(sourceText, const ['local', 'venue'])),
      notes: _extractLabeled(sourceText, const ['obs', 'observacao']),
    );
  }

  /// Removes the segments that belong to another field (local/obs/cliente) so
  /// their words can never be mistaken for the event name — "local: Aurora"
  /// must not rename an event already being created.
  static String _titleSource(String sourceText, String? clientName) {
    var cleaned = sourceText;
    for (final label in _labelNouns) {
      cleaned = cleaned.replaceAll(_labeledValue(label), ' ');
    }
    cleaned = cleaned.replaceAll(_clienteKeyword, ' ');
    final name = clientName?.trim();
    if (name != null && name.isNotEmpty) {
      cleaned = cleaned.replaceAll(
        RegExp(
          '\\b${RegExp.escape(name)}\\b',
          caseSensitive: false,
        ),
        ' ',
      );
    }
    return cleaned;
  }

  static final RegExp _clienteKeyword = RegExp(
    r'\bcliente\b',
    caseSensitive: false,
  );

  // ------------------------------------------------------------------ dates

  /// An explicit full date ("10/10/2026", "10-10-2026") wins over the relative
  /// resolver, which would otherwise read "dia 10" out of "dia 10-10-2026".
  DateTime? _extractDay(String folded) {
    final explicit = _explicitDay.firstMatch(folded);
    if (explicit != null) {
      final day = int.parse(explicit.group(1)!);
      final month = int.parse(explicit.group(2)!);
      var year = int.parse(explicit.group(3)!);
      if (year < 100) year += 2000;
      if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
        final candidate = DateTime(year, month, day);
        if (candidate.day == day && candidate.month == month) return candidate;
      }
    }
    final resolution = _dateResolver.resolve(folded);
    final resolved = resolution.dateFrom;
    if (resolved == null) return null;
    return DateTime(resolved.year, resolved.month, resolved.day);
  }

  /// Only explicit clock times are recognized. A lone time is a **start with no
  /// end** — the DJ must ask for the end instead of inventing a duration.
  ///
  /// [answering] is the field the DJ had just asked for: a bare time answering
  /// "E o horário de término?" is the **end** of the window, never a new start
  /// that would overwrite the start already informed.
  ({int? startMinutes, int? endMinutes}) _extractWindow(
    String folded, {
    PlayAgendaActionSlot? answering,
  }) {
    final matches = <({int start, int end, int minutes})>[];
    for (final m in _time.allMatches(folded)) {
      final hour = int.tryParse(m.group(1) ?? '');
      if (hour == null || hour > 24) continue;
      final minuteRaw = m.group(3);
      // "9:" and "9:3" are truncated clocks. Asking again is safer than
      // inventing the minutes the user did not say.
      if (m.group(2) == ':' && minuteRaw == null) continue;
      final minute = minuteRaw == null ? 0 : int.tryParse(minuteRaw) ?? 0;
      if (minute > 59) continue;
      if (hour == 24 && minute != 0) continue;
      matches.add((start: m.start, end: m.end, minutes: hour * 60 + minute));
    }
    if (matches.isEmpty) return (startMinutes: null, endMinutes: null);

    if (matches.length >= 2) {
      final first = matches[0];
      final second = matches[1];
      final connector = folded.substring(first.end, second.start);
      if (_isRangeConnector(connector) && second.minutes > first.minutes) {
        return (
          startMinutes: first.minutes,
          endMinutes: second.minutes,
        );
      }
    }

    final only = matches.first;
    // One single explicit clock, and the DJ had just asked for the end: what
    // the user said now is the end. The start informed earlier is preserved.
    if (matches.length == 1 && answering == PlayAgendaActionSlot.end) {
      return (startMinutes: null, endMinutes: only.minutes);
    }
    if (matches.length == 1 && answering == PlayAgendaActionSlot.start) {
      return (startMinutes: only.minutes, endMinutes: null);
    }

    final prefix = folded.substring(0, only.start);
    if (prefix.contains('antes') ||
        prefix.contains('ate ') ||
        prefix.trimRight().endsWith('ate')) {
      // "até as 22h" without a start: that is an end, not a beginning.
      return (startMinutes: null, endMinutes: only.minutes);
    }
    return (startMinutes: only.minutes, endMinutes: null);
  }

  /// Words that may appear **between** two explicit clock times without
  /// changing their meaning ("das 8h até as 9h30", "8h e termina às 9h30").
  static const Set<String> _rangeConnectorWords = {
    'de',
    'das',
    'da',
    'do',
    'dos',
    'a',
    'as',
    'ao',
    'aos',
    'ate',
    'e',
    'entre',
    'para',
    'pra',
    'mais',
    'apos',
    'h',
    'hs',
    'hrs',
    'hora',
    'horas',
    'min',
    'minuto',
    'minutos',
    'meia',
    'manha',
    'tarde',
    'noite',
    'madrugada',
    'inicio',
    'comeco',
    'comeca',
    'comecando',
    'termina',
    'termino',
    'terminando',
    'acaba',
    'acabando',
    'fim',
    'partir',
  };

  /// Validates the text between two times as connector noise. Multi-word
  /// connectors are accepted by tokens, so "até as" no longer discards the end
  /// the user informed.
  static bool _isRangeConnector(String connector) {
    final trimmed = connector.trim();
    if (trimmed.isEmpty) return false;
    for (final token in trimmed.split(RegExp(r'\s+'))) {
      if (token == '-' || token == '–' || token == '—') continue;
      final word = AssistantTextNormalizer.fold(token).replaceAll(
        RegExp(r'[^a-z]'),
        '',
      );
      // Punctuation between the times (",", "/", "+") is not a range.
      if (word.isEmpty) return false;
      if (!_rangeConnectorWords.contains(word)) return false;
    }
    return true;
  }

  // ------------------------------------------------------------------ extras

  int? _extractGuestCount(String sourceText) {
    final extraction = GuestCountExtractor.extract(sourceText);
    for (final entity in extraction.entities) {
      final raw = entity.normalizedValue;
      if (raw == null || raw.isEmpty) continue;
      final first = raw.split('-').first.trim();
      final value = int.tryParse(first);
      if (value != null && value > 0) return value;
    }
    return null;
  }

  static String? _extractClientName(String folded) {
    final captured = _clientLabel.firstMatch(folded)?.group(1)?.trim();
    if (captured == null || captured.isEmpty) return null;
    final words = <String>[];
    for (final raw in captured.split(RegExp(r'\s+'))) {
      final word = raw.replaceAll(RegExp(r'[^a-zà-ÿ]'), '');
      if (word.isEmpty) break;
      if (RegExp(r'^\d').hasMatch(word)) break;
      if (_nameStops.contains(word)) break;
      words.add(word);
      if (words.length == 3) break;
    }
    if (words.isEmpty) return null;
    return words.map(_capitalize).join(' ');
  }

  static String? _extractLabeled(String sourceText, List<String> labels) {
    for (final label in labels) {
      final match = _labeledValue(label).firstMatch(sourceText);
      final value = match?.group(1)?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  /// Value of `label: value` — and also of a bare `local escritório` opening a
  /// segment, which is how people usually type it. Stops at the next labeled
  /// field so one label never swallows the others
  /// ("local: Aurora cliente Ana").
  static RegExp _labeledValue(String label) => RegExp(
    '(?:\\b$label\\b\\s*[:=]\\s*|(?:^|[,;\\n])\\s*$label\\s+)'
    '(.+?)(?=\\s+$_labelStop\\b|\\s*[,.;!?]|\\s*\$|\$)',
    caseSensitive: false,
  );

  static final String _labelStop =
      '(?:${[..._labelNouns, 'cliente'].join('|')})';

  static const List<String> _labelNouns = [
    'local',
    'venue',
    'obs',
    'observacao',
    'observacoes',
  ];

  /// Function words that never start the name of a place.
  static const Set<String> _venueFillers = {
    'de',
    'do',
    'da',
    'dos',
    'das',
    'em',
    'no',
    'na',
    'nos',
    'nas',
  };

  /// Normalizes the informed place: drops a leading preposition and presents it
  /// as a name ("escritório" → "Escritório", "casa da praia" → "Casa da Praia").
  /// A value made only of prepositions is not a place and is discarded.
  static String? _cleanVenue(String? raw) {
    var value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    final words = value.split(RegExp(r'\s+'));
    var first = 0;
    while (first < words.length - 1 &&
        _venueFillers.contains(AssistantTextNormalizer.fold(words[first]))) {
      first++;
    }
    words.removeRange(0, first);
    value = words.join(' ').trim();
    if (value.isEmpty) return null;
    final tokens = value.split(RegExp(r'\s+'));
    if (tokens.every(
      (word) => _venueFillers.contains(AssistantTextNormalizer.fold(word)),
    )) {
      return null;
    }
    return tokens
        .map(
          (word) => _venueFillers.contains(AssistantTextNormalizer.fold(word))
              ? word
              : _capitalize(word),
        )
        .join(' ');
  }

  // ------------------------------------------------------------------- title

  /// Event *kinds* that lead the composed name.
  static const Set<String> _kindNouns = {
    'reuniao',
    'aniversario',
    'casamento',
    'bodas',
    'festa',
    'festinha',
    'comemoracao',
    'confraternizacao',
    'jantar',
    'almoco',
    'cafe',
    'cha',
    'churrasco',
    'formatura',
    'batizado',
    'ensaio',
    'show',
    'culto',
    'missa',
    'visita',
    'audiencia',
    'entrevista',
    'treinamento',
    'palestra',
    'workshop',
    'seminario',
    'congresso',
    'feira',
    'bingo',
    'leilao',
    'montagem',
    'passagem',
    'gravacao',
    'encontro',
    'recepcao',
    'apresentacao',
    'consulta',
    'prova',
  };

  /// Words that name "any" agenda entry: useful to understand the pedido, never
  /// the name of the event when the user also said what the event is.
  static const Set<String> _genericNouns = {
    'compromisso',
    'evento',
    'eventos',
    'agendamento',
    'bloco',
    'tarefa',
    'coisa',
  };

  /// Composes the event name preserving the context the user informed.
  ///
  /// "compromisso reunião com cliente Daniella, aniversário de 1 ano" becomes
  /// "Reunião com Daniella — aniversário de 1 ano": the kind leads, the client
  /// is attached and the rest of the context follows as the subject. Every word
  /// comes from the user's own text — nothing is invented.
  static String? _extractTitle(String sourceText, String? clientName) {
    final placed = _placedInAgenda.firstMatch(sourceText);
    if (placed != null) {
      final cleaned = _cleanTitle(placed.group(1) ?? '');
      if (cleaned != null) return cleaned;
    }

    final segments = _contentSegments(sourceText);
    if (segments.isEmpty) return null;

    var kindIndex = -1;
    var kindHasLexicon = false;
    for (var i = 0; i < segments.length; i++) {
      if (segments[i].any(
        (word) => _kindNouns.contains(AssistantTextNormalizer.fold(word)),
      )) {
        kindIndex = i;
        kindHasLexicon = true;
        break;
      }
    }
    if (kindIndex < 0) {
      for (var i = 0; i < segments.length; i++) {
        if (segments[i].any(
          (word) => _genericNouns.contains(AssistantTextNormalizer.fold(word)),
        )) {
          kindIndex = i;
          break;
        }
      }
    }
    if (kindIndex < 0) kindIndex = 0;

    // "compromisso reunião" loses the generic word because a real kind was
    // said; a lone "evento" is all the user said and is kept as the name.
    final kind = _joinSegment(segments[kindIndex], trimGeneric: kindHasLexicon);
    if (kind == null) return null;

    final rest = <String>[];
    for (var i = 0; i < segments.length; i++) {
      if (i == kindIndex) continue;
      final text = _joinSegment(segments[i]);
      if (text != null) rest.add(text);
    }

    final buffer = StringBuffer(_capitalize(kind));
    final client = clientName?.trim();
    if (client != null && client.isNotEmpty) buffer.write(' com $client');
    if (rest.isNotEmpty) buffer.write(' — ${rest.join(' · ')}');
    return _limitTitle(buffer.toString());
  }

  /// Splits the cleaned text into content segments, dropping the date/time
  /// expressions and the day words ("amanhã", "dia 10") that are never part of
  /// the name.
  static List<List<String>> _contentSegments(String sourceText) {
    final withoutClocks = sourceText
        .replaceAll(_time, ' , ')
        .replaceAll(_explicitDay, ' , ');
    final segments = <List<String>>[];
    for (final raw in withoutClocks.split(RegExp(r'[,;\n.]+'))) {
      final words = <String>[];
      for (final part in raw.split(RegExp(r'\s+'))) {
        final word = _stripPunctuation(part);
        if (word.isEmpty) continue;
        final token = AssistantTextNormalizer.fold(word);
        if (_dayWords.contains(token)) continue;
        words.add(word);
      }
      if (words.isNotEmpty) segments.add(words);
    }
    return segments;
  }

  /// Words that may only appear at the *edge* of a segment. Everything inside
  /// the user's phrase is preserved ("aniversário de 1 ano" keeps "de" and "1").
  static bool _isBoundaryNoise(String word, {bool generic = true}) {
    final token = AssistantTextNormalizer.fold(word);
    if (_titleStopwords.contains(token)) return true;
    if (_dayWords.contains(token)) return true;
    if (generic && _genericNouns.contains(token)) return true;
    if (PlayAgendaActionIntentResolver.isAnyMutationVerb(token)) return true;
    if (_labelNouns.contains(token)) return true;
    if (RegExp(r'^[\d/.\-]+$').hasMatch(token)) return true;
    if (_clockLike.hasMatch(token)) return true;
    return false;
  }

  /// Clock-like token the strict [_time] refused ("9:3", "9h3"): that is a
  /// truncated time, never the name of an event.
  static final RegExp _clockLike = RegExp(
    r'^\d{1,2}\s*(?:h|hs|hrs|hora|horas|:)\s*\d*$',
  );

  static String? _joinSegment(
    List<String> words, {
    bool trimGeneric = true,
  }) {
    var start = 0;
    var end = words.length;
    while (start < end &&
        _isBoundaryNoise(words[start], generic: trimGeneric)) {
      start++;
    }
    while (end > start &&
        _isBoundaryNoise(words[end - 1], generic: trimGeneric)) {
      end--;
    }
    if (start >= end) return null;
    return words.sublist(start, end).join(' ');
  }

  static String _limitTitle(String value, {int max = 90}) {
    final trimmed = value.trim();
    if (trimmed.length <= max) return trimmed;
    final cut = trimmed.substring(0, max);
    final lastSpace = cut.lastIndexOf(' ');
    return (lastSpace > 0 ? cut.substring(0, lastSpace) : cut).trim();
  }

  static String? _cleanTitle(String raw) {
    final words = <String>[];
    for (final word in raw.split(RegExp(r'\s+'))) {
      final trimmed = _stripPunctuation(word);
      if (trimmed.isEmpty) continue;
      final token = AssistantTextNormalizer.fold(trimmed);
      if (words.isEmpty && _titleStopwords.contains(token)) continue;
      words.add(trimmed);
    }
    if (words.isEmpty) return null;
    return _capitalize(words.take(4).join(' '));
  }

  static String _stripPunctuation(String word) =>
      word.replaceAll(RegExp(r'^[^\wÀ-ÿ]+'), '').replaceAll(
        RegExp(r'[^\wÀ-ÿ]+$'),
        '',
      );

  static String _capitalize(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }
}
