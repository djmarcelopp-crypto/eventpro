import '../../domain/play_agenda_actions/play_agenda_action_intent_resolver.dart';
import '../../domain/play_date_resolution/play_date_resolution_resolver.dart';
import '../../utils/assistant_text_normalizer.dart';

/// FASE 1 — structured Agenda slots extracted from natural language.
///
/// This is the deterministic understanding used by the offline reasoner. It is
/// **structural** (date/time signals + a place phrase + the remaining content),
/// not a list of example sentences, so "agenda hoje buscar a Isabella às 11h na
/// escola" and "marca uma reunião amanhã às 14h" go through the same rules.
class AgentAgendaSlots {
  const AgentAgendaSlots({
    this.dayIso,
    this.startMinutes,
    this.endMinutes,
    this.title,
    this.location,
    this.notes,
  });

  /// Civil day as `yyyy-MM-dd` (kept as a string so it survives memory slots).
  final String? dayIso;

  /// Minutes from midnight.
  final int? startMinutes;
  final int? endMinutes;
  final String? title;
  final String? location;
  final String? notes;

  bool get hasTitle => (title ?? '').trim().isNotEmpty;
  bool get hasDay => dayIso != null;
  bool get hasStart => startMinutes != null;
  bool get hasEnd => endMinutes != null;

  DateTime? get day {
    final raw = dayIso;
    if (raw == null) return null;
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  DateTime? get start => _combine(day, startMinutes);

  DateTime? get end => _combine(day, endMinutes);

  bool get isCompleteForCreate => hasTitle && hasDay && hasStart;

  bool get isEmpty =>
      dayIso == null &&
      startMinutes == null &&
      endMinutes == null &&
      !hasTitle &&
      (location ?? '').trim().isEmpty &&
      (notes ?? '').trim().isEmpty;

  Map<String, Object?> toMemorySlots() => {
    if (hasTitle) 'title': title!.trim(),
    if (dayIso != null) 'dayIso': dayIso,
    if (startMinutes != null) 'startMinutes': startMinutes,
    if (endMinutes != null) 'endMinutes': endMinutes,
    if ((location ?? '').trim().isNotEmpty) 'location': location!.trim(),
    if ((notes ?? '').trim().isNotEmpty) 'notes': notes!.trim(),
  };

  static AgentAgendaSlots fromMemory(Map<String, Object?> slots) {
    int? asInt(Object? value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '');
    }

    String? asText(Object? value) {
      final text = value?.toString().trim();
      return (text == null || text.isEmpty) ? null : text;
    }

    return AgentAgendaSlots(
      dayIso: asText(slots['dayIso']),
      startMinutes: asInt(slots['startMinutes']),
      endMinutes: asInt(slots['endMinutes']),
      title: asText(slots['title']),
      location: asText(slots['location']),
      notes: asText(slots['notes']),
    );
  }

  /// Tool arguments for `create_event`. [defaultDurationMinutes] is only used
  /// when the user did not inform an end — it is disclosed in the confirmation
  /// ("das 11:00 às 12:00"), so nothing is silently invented.
  Map<String, Object?> toToolArguments({int defaultDurationMinutes = 60}) {
    final startDate = start;
    final resolvedEnd =
        end ??
        startDate?.add(Duration(minutes: defaultDurationMinutes));
    return {
      if (hasTitle) 'title': title!.trim(),
      if (startDate != null) 'start': _isoDateTime(startDate),
      if (resolvedEnd != null) 'end': _isoDateTime(resolvedEnd),
      if ((location ?? '').trim().isNotEmpty) 'location': location!.trim(),
      if ((notes ?? '').trim().isNotEmpty) 'notes': notes!.trim(),
    };
  }

  static DateTime? _combine(DateTime? day, int? minutes) {
    if (day == null || minutes == null) return null;
    return DateTime(day.year, day.month, day.day).add(
      Duration(minutes: minutes),
    );
  }

  static String _isoDateTime(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final mo = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    final h = value.hour.toString().padLeft(2, '0');
    final mi = value.minute.toString().padLeft(2, '0');
    return '$y-$mo-${d}T$h:$mi:00';
  }
}

/// FASE 1 — what the deterministic parser understood from one turn.
class AgentAgendaSlotsResult {
  const AgentAgendaSlotsResult({
    required this.slots,
    required this.isAction,
    required this.isRead,
    required this.wantsAvailability,
    this.isClearRead = false,
  });

  final AgentAgendaSlots slots;

  /// True when the turn asks for a change (a write flow).
  final bool isAction;

  /// True when the turn asks about existing data (a read flow).
  final bool isRead;

  /// True when the read is specifically about free/busy.
  final bool wantsAvailability;

  /// True only for an **unambiguous consultation** — an explicit read cue or a
  /// question lead. It is what lets an open creation intent ("Consegue marcar
  /// um compromisso?") step aside when the user asks "O que tenho amanhã?" —
  /// without mistaking a slot answer like "Hoje às 11." for a consultation.
  final bool isClearRead;
}

/// FASE 1 — deterministic natural-language understanding for the Agenda.
///
/// Reuses the app's existing date resolver and the create-verb lexicon instead
/// of inventing a second grammar.
class AgentAgendaSlotParser {
  AgentAgendaSlotParser({DateTime Function()? clock})
    : _dateResolver = LocalPlayDateResolver(clock: clock);

  final LocalPlayDateResolver _dateResolver;

  static final RegExp _explicitDay = RegExp(
    r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})\b',
  );

  static final RegExp _time = RegExp(
    r'(\d{1,2})\s*(h(?:oras?|rs?)?|:)\s*(\d{2})?(?!\d)',
  );

  /// "às 11" / "as 11" — hora cheia dita sem o "h" nem ":". Muito comum em
  /// PT-BR; sem isso "Hoje às 11." perderia o horário.
  static final RegExp _bareHour = RegExp(
    r'\b(?:as|a)\s+(\d{1,2})(?!\d)',
    caseSensitive: false,
  );

  static final RegExp _placePhrase = RegExp(
    r'\b(?:na|no|em)\s+([a-zà-ÿ][a-zà-ÿ\s]{1,30}?)\s*$',
    caseSensitive: false,
  );

  static final RegExp _audiencePhrase = RegExp(
    r'\b(?:para|com)\s+\d{1,4}\s+(?:pessoas|convidados?|convidada?s?)\b',
    caseSensitive: false,
  );

  static const Set<String> _articles = {
    'o',
    'a',
    'os',
    'as',
    'um',
    'uma',
    'uns',
    'umas',
  };

  static const Set<String> _timeNoise = {
    'as',
    'hs',
    'hrs',
    'h',
    'hora',
    'horas',
    'horario',
    'min',
    'minuto',
    'minutos',
    'dia',
    'meia',
    'meio',
    'ate',
    'antes',
    'das',
    'da',
    'do',
    'de',
    'entre',
    'periodo',
    'inicio',
    'termino',
    'comeco',
    'fim',
    'partir',
  };

  static const Set<String> _dayWords = {
    'hoje',
    'amanha',
    'ontem',
    'anteontem',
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

  /// Words that only exist in the request frame, never in the event name.
  static const Set<String> _leadingRequestWords = {
    'agenda',
    'agendar',
    'agende',
    'marca',
    'marcar',
    'marque',
    'cria',
    'criar',
    'crie',
    'anota',
    'anotar',
    'coloca',
    'colocar',
    'coloque',
    'adiciona',
    'adicionar',
    'inclui',
    'incluir',
    'insere',
    'inserir',
    'registra',
    'registrar',
    'reserva',
    'reservar',
    'quero',
    'queria',
    'gostaria',
    'preciso',
    'precisa',
    'consegue',
    'conseguiu',
    'pode',
    'poderia',
    'favor',
    'monta',
    'montar',
    'organiza',
    'organizar',
    'planeja',
    'planejar',
    'faz',
    'fazer',
    'me',
    'por',
    'para',
    'pra',
    'novo',
    'nova',
  };

  static const Set<String> _genericNouns = {
    'compromisso',
    'compromissos',
    'evento',
    'eventos',
    'agendamento',
    'bloco',
    'tarefa',
    'coisa',
  };

  static const List<String> _questionLeads = [
    'como',
    'qual',
    'quais',
    'quando',
    'onde',
    'quem',
    'quanto',
    'quantos',
    'quantas',
    'cadê',
    'cade',
    'oq',
  ];

  static const List<String> _readCues = [
    'o que tenho',
    'oq tenho',
    'o que eu tenho',
    'tenho algum',
    'tenho alguma',
    'tem algum',
    'tem alguma',
    'existe algum',
    'existe alguma',
    'estou livre',
    'estou ocupado',
    'estou disponivel',
    'minha agenda',
    'me mostra',
    'me mostre',
    'me diga',
    'mostrar',
    'mostre',
    'listar',
    'liste',
    'lista de',
    'proximo evento',
    'proximo compromisso',
    'meu dia',
    'voce tem',
  ];

  static const List<String> _availabilityCues = [
    'livre',
    'disponivel',
    'ocupado',
    'conflito',
    'choque de horario',
    'posso marcar',
    'tem horario',
    'tenho horario',
    'esta vago',
    'ta vago',
  ];

  /// Parses one turn. Pure: never queries, never writes.
  AgentAgendaSlotsResult parse(String sourceText) {
    final folded = AssistantTextNormalizer.fold(sourceText).trim();
    if (folded.isEmpty) {
      return const AgentAgendaSlotsResult(
        slots: AgentAgendaSlots(),
        isAction: false,
        isRead: false,
        wantsAvailability: false,
      );
    }

    final day = _extractDay(sourceText, folded);
    final window = _extractWindow(folded);
    final location = _extractLocation(sourceText);
    final title = _extractTitle(
      sourceText,
      location: location,
      folded: folded,
    );

    final slots = AgentAgendaSlots(
      dayIso: day,
      startMinutes: window.startMinutes,
      endMinutes: window.endMinutes,
      title: title,
      location: location,
    );

    final hasCreateVerb = _hasCreateVerb(folded);
    final strongRead = _hasStrongReadCue(folded);
    final looksLikeRead = _looksLikeRead(folded);
    final hasAgendaNoun = _hasAgendaNoun(folded);
    final wantsAvailability = _wantsAvailability(folded);
    final hasTemporal = day != null || window.startMinutes != null;
    final hasObject = title != null && title.trim().isNotEmpty;

    // ORDEM (write) vs CONSULTA (read) — structural, not a sentence list.
    // A create verb wins (even with a "?"), unless an unambiguous read cue
    // dominates. Without a create verb, a turn is an action only when it brings
    // both a temporal anchor and an object to create.
    final bool isAction;
    if (hasCreateVerb && !strongRead) {
      isAction = true;
    } else if (looksLikeRead || strongRead) {
      isAction = false;
    } else if (hasTemporal && hasObject) {
      isAction = true;
    } else {
      isAction = false;
    }

    final agendaScoped =
        hasAgendaNoun || hasTemporal || wantsAvailability;
    final isRead =
        !isAction &&
        agendaScoped &&
        (looksLikeRead || hasAgendaNoun || hasTemporal || wantsAvailability);

    return AgentAgendaSlotsResult(
      slots: slots,
      isAction: isAction,
      isRead: isRead,
      wantsAvailability: wantsAvailability,
      isClearRead:
          !isAction &&
          (strongRead || looksLikeRead || wantsAvailability),
    );
  }

  // ------------------------------------------------------------------ dates

  String? _extractDay(String sourceText, String folded) {
    final explicit = _explicitDay.firstMatch(folded);
    if (explicit != null) {
      final day = int.parse(explicit.group(1)!);
      final month = int.parse(explicit.group(2)!);
      var year = int.parse(explicit.group(3)!);
      if (year < 100) year += 2000;
      if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
        final candidate = DateTime(year, month, day);
        if (candidate.day == day && candidate.month == month) {
          return _isoDay(candidate);
        }
      }
    }
    final resolution = _dateResolver.resolve(sourceText);
    final resolved = resolution.dateFrom;
    if (resolved == null) return null;
    return _isoDay(DateTime(resolved.year, resolved.month, resolved.day));
  }

  // ------------------------------------------------------------------ clock

  ({int? startMinutes, int? endMinutes}) _extractWindow(String folded) {
    final matches = <({int start, int end, int minutes})>[];
    for (final m in _time.allMatches(folded)) {
      final hour = int.tryParse(m.group(1) ?? '');
      if (hour == null || hour > 24) continue;
      final separator = m.group(2) ?? '';
      final minuteRaw = m.group(3);
      if (separator == ':' && minuteRaw == null) continue;
      final minute = minuteRaw == null ? 0 : int.tryParse(minuteRaw) ?? 0;
      if (minute > 59) continue;
      if (hour == 24 && minute != 0) continue;
      matches.add((start: m.start, end: m.end, minutes: hour * 60 + minute));
    }
    if (matches.isEmpty) {
      final bare = _bareHour.firstMatch(folded);
      final hour = bare == null ? null : int.tryParse(bare.group(1) ?? '');
      if (hour != null && hour <= 24) {
        return (startMinutes: hour * 60, endMinutes: null);
      }
      return (startMinutes: null, endMinutes: null);
    }

    if (matches.length >= 2) {
      final first = matches[0];
      final second = matches[1];
      final connector = folded.substring(first.end, second.start);
      if (_isRangeConnector(connector) && second.minutes > first.minutes) {
        return (startMinutes: first.minutes, endMinutes: second.minutes);
      }
    }

    final only = matches.first;
    final prefix = folded.substring(0, only.start);
    if (prefix.contains('antes') ||
        prefix.trimRight().endsWith('ate') ||
        prefix.trimRight().endsWith('ate as')) {
      return (startMinutes: null, endMinutes: only.minutes);
    }
    return (startMinutes: only.minutes, endMinutes: null);
  }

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

  static bool _isRangeConnector(String connector) {
    final trimmed = connector.trim();
    if (trimmed.isEmpty) return false;
    for (final token in trimmed.split(RegExp(r'\s+'))) {
      if (token == '-' || token == '–' || token == '—') continue;
      final word = AssistantTextNormalizer.fold(
        token,
      ).replaceAll(RegExp(r'[^a-z]'), '');
      if (word.isEmpty) return false;
      if (!_rangeConnectorWords.contains(word)) return false;
    }
    return true;
  }

  // ------------------------------------------------------------------ place

  String? _extractLocation(String sourceText) {
    final cleaned = sourceText
        .trim()
        .replaceAll(RegExp(r'[.!?,;]+$'), '')
        .trim();
    final match = _placePhrase.firstMatch(cleaned);
    final raw = match?.group(1)?.trim();
    if (raw == null || raw.isEmpty) return null;
    // "no dia 10", "na segunda" etc. are temporal, never a place.
    final firstToken = AssistantTextNormalizer.fold(
      raw.split(RegExp(r'\s+')).first,
    ).replaceAll(RegExp(r'[^a-z]'), '');
    if (firstToken.isEmpty) return null;
    if (_dayWords.contains(firstToken)) return null;
    if (_timeNoise.contains(firstToken)) return null;
    return _cleanPlace(raw);
  }

  static const Set<String> _placeFillers = {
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
    'a',
    'o',
    'as',
    'os',
  };

  static String? _cleanPlace(String raw) {
    final words = raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    var first = 0;
    while (first < words.length - 1 &&
        _placeFillers.contains(AssistantTextNormalizer.fold(words[first]))) {
      first++;
    }
    if (first >= words.length) return null;
    final kept = words.sublist(first);
    if (kept.every(
      (w) => _placeFillers.contains(AssistantTextNormalizer.fold(w)),
    )) {
      return null;
    }
    return kept
        .map(
          (w) => _placeFillers.contains(AssistantTextNormalizer.fold(w))
              ? w.toLowerCase()
              : _capitalize(w),
        )
        .join(' ');
  }

  // ------------------------------------------------------------------ title

  String? _extractTitle(
    String sourceText, {
    required String? location,
    required String folded,
  }) {
    // Normalize punctuation first: the place phrase is anchored at the end of
    // the sentence, so a trailing "." ("... na escola.") would otherwise keep
    // the location glued to the title ("Buscar Isabella na escola").
    var work = sourceText.replaceAll(RegExp(r'[.!?,;:]+'), ' ');
    work = work.replaceAll(_audiencePhrase, ' ');
    work = work.replaceAll(_time, ' ');
    work = work.replaceAll(_bareHour, ' ');
    work = work.replaceAll(_explicitDay, ' ');
    if (location != null) {
      work = work.replaceAll(_placePhrase, ' ');
    }

    final kept = <String>[];
    for (final raw in work.split(RegExp(r'\s+'))) {
      final stripped = raw.replaceAll(RegExp(r'^[^\wÀ-ÿ]+|[^\wÀ-ÿ]+$'), '');
      if (stripped.isEmpty) continue;
      final token = AssistantTextNormalizer.fold(stripped).replaceAll(
        RegExp(r'[^a-z0-9]'),
        '',
      );
      if (token.isEmpty) continue;
      if (RegExp(r'^\d+$').hasMatch(token)) continue;
      if (_dayWords.contains(token)) continue;
      if (_timeNoise.contains(token)) continue;
      if (_articles.contains(token)) continue;
      kept.add(stripped);
    }

    var start = 0;
    while (start < kept.length &&
        _leadingRequestWords.contains(
          AssistantTextNormalizer.fold(kept[start]).replaceAll(
            RegExp(r'[^a-z]'),
            '',
          ),
        )) {
      start++;
    }
    while (start < kept.length &&
        _articles.contains(AssistantTextNormalizer.fold(kept[start]))) {
      start++;
    }
    final result = kept.sublist(start);
    if (result.isEmpty) return null;

    // A lone generic noun ("evento", "compromisso") is not a name — the agent
    // asks for the real one instead of inventing it.
    if (result.length == 1 &&
        _genericNouns.contains(AssistantTextNormalizer.fold(result.first))) {
      return null;
    }
    return _capitalize(result.join(' '));
  }

  // ---------------------------------------------------------------- signals

  static bool _hasCreateVerb(String folded) {
    for (final word in folded.split(RegExp(r'[^a-z0-9]+'))) {
      if (word.isEmpty) continue;
      if (PlayAgendaActionIntentResolver.isCreateVerb(word)) return true;
    }
    return false;
  }

  static bool _hasAgendaNoun(String folded) {
    const nouns = ['agenda', 'compromisso', 'evento', 'reuniao', 'agendamento'];
    for (final noun in nouns) {
      if (RegExp('(^|[^a-z])$noun([^a-z]|\$)').hasMatch(folded)) return true;
    }
    return false;
  }

  static bool _hasStrongReadCue(String folded) {
    for (final cue in _readCues) {
      if (folded.contains(cue)) return true;
    }
    return false;
  }

  static bool _looksLikeRead(String folded) {
    if (folded.endsWith('?')) return true;
    for (final lead in _questionLeads) {
      if (folded.startsWith('$lead ') || folded == lead) return true;
    }
    return false;
  }

  static bool _wantsAvailability(String folded) {
    for (final cue in _availabilityCues) {
      if (folded.contains(cue)) return true;
    }
    return false;
  }

  static String _isoDay(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _capitalize(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }
}
