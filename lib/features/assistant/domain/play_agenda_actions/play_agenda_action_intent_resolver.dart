import '../../utils/assistant_text_normalizer.dart';

/// CAMADA 2 — kind of Agenda mutation the DJ PRO AI understood.
enum PlayAgendaActionKind {
  none,
  createEvent,
  editEvent,
  cancelEvent;

  bool get isMutation => this != PlayAgendaActionKind.none;
}

/// Result of resolving a user turn against the Agenda mutation grammar.
class PlayAgendaActionIntent {
  const PlayAgendaActionIntent({
    this.kind = PlayAgendaActionKind.none,
    this.reason = '',
  });

  final PlayAgendaActionKind kind;
  final String reason;

  bool get isMutation => kind.isMutation;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'reason': reason,
    'mutatesErp': kind.isMutation,
  };
}

/// Deterministic READ×ACTION resolver for the Agenda domain.
///
/// The distinction is structural, not a list of example sentences: it combines
/// a **verb lexicon by stem + conjugation suffix** with **domain nouns**, an
/// explicit date/time signal and a **read-cue precedence**. That makes the
/// rule reusable by the next domains (clientes, orçamentos, …) — only the noun
/// lexicon changes.
///
/// Precedence:
/// 1. negated mutation ("não agende") → none
/// 2. cancel verb + agenda noun → cancelEvent
/// 3. edit verb + agenda noun → editEvent
/// 4. create verb + (agenda noun or explicit date/time) → createEvent
/// 5. soft create verb ("montar/organizar") + agenda noun → createEvent
/// 6. otherwise → none
///
/// A dominant read cue ("o que tenho", "estou livre", "quais", "como está") or
/// a verb match that is only a noun ("minha agenda") yields none, so the whole
/// existing read path keeps its behavior.
class PlayAgendaActionIntentResolver {
  const PlayAgendaActionIntentResolver();

  /// Verbs are matched by stem + conjugation suffix. Orthographic alternations
  /// ("marcar" → "marque", "colocar" → "coloque") are covered by carrying both
  /// the infinitive and the alternating stem.
  static const List<String> _createStems = [
    'agend',
    'marc',
    'marqu',
    'cri',
    'cadastr',
    'coloc',
    'coloqu',
    'adicion',
    'inclu',
    'reserv',
    'anot',
    'registr',
    'inser',
    'agreg',
  ];

  /// "montar/organizar/planejar um evento" — a request, expressed without an
  /// explicit scheduling verb. Requires an agenda noun to fire.
  static const List<String> _softCreateStems = [
    'mont',
    'organiz',
    'planej',
    'prepar',
    'estrutur',
  ];

  static const List<String> _editStems = [
    'alter',
    'mud',
    'atualiz',
    'edit',
    'troc',
    'troqu',
    'reagend',
    'remarc',
    'remarqu',
    'ajust',
  ];

  static const List<String> _cancelStems = [
    'cancel',
    'remov',
    'exclu',
    'apag',
    'apagu',
    'delet',
    'desmarc',
    'desmarqu',
  ];

  static const Set<String> _irregularVerbs = {
    'poe',
    'poem',
    'por',
    'bota',
    'botar',
    'bote',
    'boto',
  };

  static const Set<String> _verbSuffixes = {
    'ar',
    'e',
    'ue',
    'a',
    'o',
    'as',
    'os',
    'am',
    'amos',
    'aram',
    'ei',
    'ou',
    'em',
    'es',
    'er',
    'ir',
    'i',
    'iu',
    'eremos',
    'aremos',
    'aria',
    'irmos',
  };

  static const List<String> _agendaNouns = [
    'evento',
    'eventos',
    'aniversario',
    'aniversarios',
    'casamento',
    'casamentos',
    'reuniao',
    'reunioes',
    'compromisso',
    'compromissos',
    'festa',
    'festas',
    'show',
    'shows',
    'ensaio',
    'ensaio',
    'visita',
    'visitas',
    'formatura',
    'batizado',
    'churrasco',
    'palestra',
    'entrevista',
    'audiencia',
    'consulta',
    'consultas',
    'montagem',
    'desmontagem',
    'entrega',
    'retirada',
    'agenda',
    'agendamento',
    'agendamentos',
    'tarefa',
    'tarefas',
    'lembrete',
    'lembretes',
    'almoco',
    'almocos',
    'jantar',
    'jantares',
    'cafe',
    'call',
    'meeting',
    'treinamento',
    'workshop',
    'feira',
    'congresso',
    'seminario',
    'culto',
    'missa',
    'treino',
    'treinos',
    'aula',
    'aulas',
    'prova',
    'exame',
    'viagem',
    'corrida',
    'gravacao',
    'filmagem',
  ];

  /// Cues that mark the turn as a consultation about the agenda. When one is
  /// present the turn is never read as an action — the read pipeline keeps it.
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
    'como esta',
    'como estao',
    'que horas',
    'quando ',
    'quais',
    'qual ',
    'me mostra',
    'me mostre',
    'me diga',
    'mostrar',
    'mostre',
    'listar',
    'liste',
    'lista de',
    'verificar se',
    'checar se',
    'conflito',
    'disponibilidade',
    'proximo evento',
    'proximo compromisso',
    'meu dia',
    'voce tem',
    'consulte',
    'consultar',
    'buscar',
    'busque',
    'procurar',
  ];

  /// Explicit request constructions make a mutation verb unambiguous even when
  /// a read cue also appears ("consegue montar um evento…").
  static const List<String> _requestCues = [
    'quero que',
    'queria que',
    'gostaria que',
    'preciso que',
    'pode ',
    'poderia',
    'consegue',
    'consegui',
    'por favor',
    'me ajuda',
    'vamos',
    'quero ',
    'preciso ',
  ];

  /// Whether the turn looks like a consultation about the agenda (so a
  /// creation in progress should step aside) instead of an answer.
  bool looksLikeConsultation(String sourceText) {
    final folded = AssistantTextNormalizer.fold(sourceText).trim();
    if (folded.isEmpty) return false;
    if (_hasAny(folded, _readCues)) return true;
    return RegExp(
      r'^(e|qual|quais|quando|como|onde|quem|o que|oq)\b',
    ).hasMatch(folded);
  }

  PlayAgendaActionIntent resolve(String sourceText) {
    final folded = AssistantTextNormalizer.fold(sourceText).trim();
    if (folded.isEmpty) return const PlayAgendaActionIntent();

    final words = _words(folded);
    if (_isNegated(words)) {
      return const PlayAgendaActionIntent(
        reason: 'mutação negada pelo usuário',
      );
    }

    final hasNoun = _hasAgendaNoun(words);
    final hasDateTime = _hasDateTimeSignal(folded);
    final hasReadCue = _hasAny(folded, _readCues);
    final hasRequestCue = _hasAny(folded, _requestCues);

    if (_hasVerb(words, _cancelStems) && hasNoun) {
      return const PlayAgendaActionIntent(
        kind: PlayAgendaActionKind.cancelEvent,
        reason: 'verbo de cancelamento + substantivo da agenda',
      );
    }
    if (_hasVerb(words, _editStems) && hasNoun) {
      return const PlayAgendaActionIntent(
        kind: PlayAgendaActionKind.editEvent,
        reason: 'verbo de alteração + substantivo da agenda',
      );
    }

    final actionable = hasNoun || hasDateTime;
    final readDominates = hasReadCue && !hasRequestCue;
    if (_hasVerb(words, _createStems) && actionable && !readDominates) {
      return const PlayAgendaActionIntent(
        kind: PlayAgendaActionKind.createEvent,
        reason: 'verbo de criação + alvo da agenda',
      );
    }
    if (_hasVerb(words, _softCreateStems) && hasNoun && !readDominates) {
      return const PlayAgendaActionIntent(
        kind: PlayAgendaActionKind.createEvent,
        reason: 'pedido de montar/organizar um evento',
      );
    }
    return const PlayAgendaActionIntent();
  }

  /// Whether one folded token is a mutation verb of the create family. Used by
  /// the title extractor so a verb is never taken as part of the event name.
  static bool isCreateVerb(String foldedWord) =>
      _matchesVerb(foldedWord, _createStems) ||
      _matchesVerb(foldedWord, _softCreateStems) ||
      _irregularVerbs.contains(foldedWord.trim());

  static bool isAnyMutationVerb(String foldedWord) =>
      isCreateVerb(foldedWord) ||
      _matchesVerb(foldedWord, _editStems) ||
      _matchesVerb(foldedWord, _cancelStems);

  static List<String> _words(String folded) => folded
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList(growable: false);

  static bool _hasVerb(List<String> words, List<String> stems) =>
      words.any((word) => _matchesVerb(word, stems));

  static bool _matchesVerb(String word, List<String> stems) {
    final token = word.trim();
    if (token.isEmpty) return false;
    // "marco" is both "março" (month) and a rare first-person form of marcar.
    // The month meaning dominates in this domain, so it is never a verb here.
    if (token == 'marco') return false;
    for (final stem in stems) {
      if (!token.startsWith(stem)) continue;
      final remainder = token.substring(stem.length);
      if (_verbSuffixes.contains(remainder)) return true;
    }
    return false;
  }

  static bool _hasAgendaNoun(List<String> words) {
    for (final word in words) {
      if (_agendaNouns.contains(word)) return true;
    }
    return false;
  }

  static bool _hasDateTimeSignal(String folded) {
    if (RegExp(r'\b\d{1,2}[/.\-]\d{1,2}([/.\-]\d{2,4})?\b').hasMatch(folded)) {
      return true;
    }
    if (RegExp(r'\b\d{1,2}\s*(h|:)\s*\d{0,2}').hasMatch(folded)) return true;
    if (RegExp(r'\bdia\s+\d{1,2}\b').hasMatch(folded)) return true;
    return _hasAny(folded, const [
      'amanha',
      'depois de amanha',
      'hoje',
      'ontem',
      'segunda',
      'terca',
      'quarta',
      'quinta',
      'sexta',
      'sabado',
      'domingo',
      'semana que vem',
      'proxima semana',
      'proximo mes',
      'mes que vem',
      'janeiro',
      'fevereiro',
      'marco de',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ]);
  }

  static bool _isNegated(List<String> words) {
    if (!_hasVerb(words, _createStems) &&
        !_hasVerb(words, _softCreateStems) &&
        !_hasVerb(words, _cancelStems) &&
        !_hasVerb(words, _editStems)) {
      return false;
    }
    // Structural, not a duplicated stem list: a negation word shortly before a
    // mutation verb ("não agende", "nunca marque", "não vou criar") turns the
    // turn off. Reuses the same lexicon as the verb detection, so "marque" and
    // "coloque" (qu-alternation) are covered too.
    for (var i = 0; i < words.length; i++) {
      if (!_isNegationWord(words[i])) continue;
      for (var j = i + 1; j < words.length && j <= i + 3; j++) {
        if (isAnyMutationVerb(words[j])) return true;
      }
    }
    return false;
  }

  static bool _isNegationWord(String word) =>
      word == 'nao' || word == 'nunca' || word == 'jamais';

  static bool _hasAny(String folded, List<String> needles) {
    for (final needle in needles) {
      if (folded.contains(needle)) return true;
    }
    return false;
  }
}
