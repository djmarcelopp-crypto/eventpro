import '../../utils/assistant_text_normalizer.dart';

/// Conversational (non-ERP) intent of a user turn.
///
/// Separate from `AssistantIntentType`: that enum describes what the user wants
/// from the ERP and is resolved by the classifier/planner. This one describes
/// the *social* register of the message, which must never reach the ERP planner
/// as an "unidentified intention".
enum PlayConversationalIntentKind {
  /// Not a social turn — the operational pipeline owns it.
  none,

  /// "oi", "olá", "bom dia", "boa tarde", "boa noite".
  greeting,

  /// "até mais", "tchau", "falou", "até logo".
  farewell,

  /// "obrigado", "valeu", "agradeço".
  thanks,

  /// "tudo bem?", "como vai?", "beleza?", "tudo certo?".
  wellbeing,

  /// "quem é você?", "qual seu nome?".
  identity,

  /// "o que você faz?", "como pode me ajudar?", "qual a sua função?".
  capability,

  /// "deixa pra lá", "esquece", "não importa".
  smallTalk,

  /// "kkkk", "haha", "rsrs", "que legal", "que bom", "show", "top", "entendi",
  /// "combinado". Laughter and acknowledgement: a casual turn that must ALWAYS
  /// be answered as conversation — never as an unidentified intention and never
  /// as a capability report.
  casual,

  /// "então vou tirar o dia de folga", "então tá tranquilo", "vou dormir".
  /// The user states what they will do with what the last turn showed. The
  /// reply acknowledges the decision and cites the active window when it is
  /// safe to do so.
  positioning,
}

/// A resolved social turn.
class PlayConversationalIntent {
  const PlayConversationalIntent._({
    required this.kind,
    required this.meaningfulTokens,
  });

  const PlayConversationalIntent.none()
    : this._(
        kind: PlayConversationalIntentKind.none,
        meaningfulTokens: const <String>[],
      );

  final PlayConversationalIntentKind kind;

  /// Tokens that survived filler/social removal. Always empty for a social
  /// turn — that emptiness is what makes the classification safe.
  final List<String> meaningfulTokens;

  bool get isSocial => kind != PlayConversationalIntentKind.none;
}

/// Deterministic resolver for social turns.
///
/// Deliberately **not** a phrase list: it removes the social/filler vocabulary
/// and only classifies the turn as social when nothing meaningful is left.
/// "Bom dia" is social; "bom dia, o que tenho amanhã?" is not — the operational
/// content survives and the ERP pipeline keeps the turn.
///
/// The same vocabulary also decides the kind, so a single word ("valeu") and a
/// full sentence ("muito obrigado por isso") land on the same intent.
class PlayConversationalIntentResolver {
  const PlayConversationalIntentResolver();

  /// A social turn is short. A long sentence that merely opens with "bom dia"
  /// belongs to the operational pipeline.
  static const int maxSocialTokens = 8;

  /// Lexical families. A token may belong to only one family: overlapping
  /// membership would make the kind depend on iteration order.
  static const Map<String, PlayConversationalIntentKind> _families = {
    // greeting
    'bom': PlayConversationalIntentKind.greeting,
    'boa': PlayConversationalIntentKind.greeting,
    'dia': PlayConversationalIntentKind.greeting,
    'tarde': PlayConversationalIntentKind.greeting,
    'noite': PlayConversationalIntentKind.greeting,
    'madrugada': PlayConversationalIntentKind.greeting,
    'saudacoes': PlayConversationalIntentKind.greeting,
    'hello': PlayConversationalIntentKind.greeting,
    'hi': PlayConversationalIntentKind.greeting,
    'eai': PlayConversationalIntentKind.greeting,
    'opa': PlayConversationalIntentKind.greeting,
    'ei': PlayConversationalIntentKind.greeting,
    'oi': PlayConversationalIntentKind.greeting,
    'ola': PlayConversationalIntentKind.greeting,

    // farewell
    'tchau': PlayConversationalIntentKind.farewell,
    'xau': PlayConversationalIntentKind.farewell,
    'adeus': PlayConversationalIntentKind.farewell,
    'falou': PlayConversationalIntentKind.farewell,
    'fui': PlayConversationalIntentKind.farewell,
    'ate': PlayConversationalIntentKind.farewell,
    'logo': PlayConversationalIntentKind.farewell,
    'breve': PlayConversationalIntentKind.farewell,
    'mais': PlayConversationalIntentKind.farewell,

    // thanks
    'obrigado': PlayConversationalIntentKind.thanks,
    'obrigada': PlayConversationalIntentKind.thanks,
    'valeu': PlayConversationalIntentKind.thanks,
    'agradeco': PlayConversationalIntentKind.thanks,
    'gratidao': PlayConversationalIntentKind.thanks,
    'agradecido': PlayConversationalIntentKind.thanks,
    'agradecida': PlayConversationalIntentKind.thanks,
    'obg': PlayConversationalIntentKind.thanks,
    'vlw': PlayConversationalIntentKind.thanks,

    // wellbeing
    'bem': PlayConversationalIntentKind.wellbeing,
    'tudo': PlayConversationalIntentKind.wellbeing,
    'certo': PlayConversationalIntentKind.wellbeing,
    'tranquilo': PlayConversationalIntentKind.wellbeing,
    'tranquila': PlayConversationalIntentKind.wellbeing,
    'indo': PlayConversationalIntentKind.wellbeing,
    'melhor': PlayConversationalIntentKind.wellbeing,
    'melhoras': PlayConversationalIntentKind.wellbeing,
    'beleza': PlayConversationalIntentKind.wellbeing,
    'joia': PlayConversationalIntentKind.wellbeing,
    'otimo': PlayConversationalIntentKind.wellbeing,
    'vai': PlayConversationalIntentKind.wellbeing,

    // identity
    'quem': PlayConversationalIntentKind.identity,
    'nome': PlayConversationalIntentKind.identity,
    'chama': PlayConversationalIntentKind.identity,
    'chamas': PlayConversationalIntentKind.identity,
    'apresenta': PlayConversationalIntentKind.identity,

    // capability
    'faz': PlayConversationalIntentKind.capability,
    'fazer': PlayConversationalIntentKind.capability,
    'funcao': PlayConversationalIntentKind.capability,
    'funcoes': PlayConversationalIntentKind.capability,
    'ajudar': PlayConversationalIntentKind.capability,
    'ajuda': PlayConversationalIntentKind.capability,
    'ajudas': PlayConversationalIntentKind.capability,
    'serve': PlayConversationalIntentKind.capability,
    'serves': PlayConversationalIntentKind.capability,
    'util': PlayConversationalIntentKind.capability,
    'capacidade': PlayConversationalIntentKind.capability,
    'capaz': PlayConversationalIntentKind.capability,
    'habilidade': PlayConversationalIntentKind.capability,
    'habilidades': PlayConversationalIntentKind.capability,
    'trabalha': PlayConversationalIntentKind.capability,
    'conhece': PlayConversationalIntentKind.capability,
    'sabe': PlayConversationalIntentKind.capability,
    'sabes': PlayConversationalIntentKind.capability,
    'consegue': PlayConversationalIntentKind.capability,

    // smallTalk
    'deixa': PlayConversationalIntentKind.smallTalk,
    'deixar': PlayConversationalIntentKind.smallTalk,
    'esquece': PlayConversationalIntentKind.smallTalk,
    'esquecer': PlayConversationalIntentKind.smallTalk,
    'esqueci': PlayConversationalIntentKind.smallTalk,
    'nada': PlayConversationalIntentKind.smallTalk,
    'importa': PlayConversationalIntentKind.smallTalk,
    'relaxa': PlayConversationalIntentKind.smallTalk,

    // casual — laughter and acknowledgement ("kkkk", "show", "que legal").
    // These used to be treated as noise, so a bare "kkkk" left nothing to
    // classify and fell into the capability report. They are conversation.
    'kkk': PlayConversationalIntentKind.casual,
    'kkkk': PlayConversationalIntentKind.casual,
    'kkkkk': PlayConversationalIntentKind.casual,
    'haha': PlayConversationalIntentKind.casual,
    'hahaha': PlayConversationalIntentKind.casual,
    'hehe': PlayConversationalIntentKind.casual,
    'rs': PlayConversationalIntentKind.casual,
    'rsrs': PlayConversationalIntentKind.casual,
    'legal': PlayConversationalIntentKind.casual,
    'show': PlayConversationalIntentKind.casual,
    'top': PlayConversationalIntentKind.casual,
    'entendi': PlayConversationalIntentKind.casual,
    'combinado': PlayConversationalIntentKind.casual,
    'bacana': PlayConversationalIntentKind.casual,
    'massa': PlayConversationalIntentKind.casual,
    'maneiro': PlayConversationalIntentKind.casual,

    // positioning — what the user decided to do with what was just shown.
    'folga': PlayConversationalIntentKind.positioning,
    'folgar': PlayConversationalIntentKind.positioning,
    'dormir': PlayConversationalIntentKind.positioning,
    'descansar': PlayConversationalIntentKind.positioning,
    'descanso': PlayConversationalIntentKind.positioning,
  };

  /// Tokens that carry no request on their own and have no social family.
  /// Removing them never changes the meaning of an operational question.
  static const Set<String> _filler = {
    'por', 'favor', 'ai', 'dj', 'pro', 'cara', 'entao', 'so', 'esta', 'ta',
    'e', 'o', 'a', 'os', 'as', 'meu', 'minha', 'de', 'do', 'da', 'em', 'no',
    'na', 'pra', 'para', 'com', 'voce', 'vc', 'eu', 'que', 'qual', 'quais',
    'como', 'me', 'te', 'se', 'um', 'uma', 'hey', 'sim', 'nao', 'ja', 'agora',
    'hoje', 'poxa', 'nossa', 'nos', 'nosso', 'sua', 'seu', 'aqui', 'la', 'mas',
    'eita', 'ah', 'aham', 'hmm', 'hum', 'flw', 'mesmo', 'vou', 'tirar',
    'muito', 'muita', 'isso', 'tambem', 'tava', 'estava', 'vamos', 'es', 'ok',
    'okay', 'blz', 'perfeito', 'pode', 'podes',
  };

  /// Tokens that make a greeting a *real* greeting. "bom dia" is a greeting;
  /// a bare "bom" (or "que bom") is an acknowledgement, never a greeting.
  static const Set<String> _dayPeriod = {
    'dia',
    'tarde',
    'noite',
    'madrugada',
    'saudacoes',
  };

  /// Greeting tokens that only greet when a day period (or a person) follows.
  static const Set<String> _standaloneGreeting = {'bom', 'boa'};

  /// Words that turn a turn into a decision about what was just shown.
  static const Set<String> _positioningMarkers = {'entao', 'nesse', 'caso'};

  /// Wellbeing words that become positioning when the turn is a decision
  /// ("então tá tranquilo") instead of a question ("tudo tranquilo?").
  static const Set<String> _positioningResolutions = {
    'tranquilo',
    'tranquila',
    'sossegado',
    'sossegada',
  };

  /// Resolves the social register of [rawText].
  ///
  /// [operationalVocabulary] is the answer for the *whole* turn: when the ERP
  /// pipeline already recognized operational content ("comercial", "pendência",
  /// "foto"…), the turn is never social even if it opens with "bom dia".
  PlayConversationalIntent resolve(
    String rawText, {
    bool operationalVocabulary = false,
  }) {
    if (operationalVocabulary) return const PlayConversationalIntent.none();

    final folded = AssistantTextNormalizer.fold(rawText);
    final tokens = folded
        .split(RegExp(r'[^a-z0-9]+'))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) return const PlayConversationalIntent.none();
    if (tokens.length > maxSocialTokens) {
      return const PlayConversationalIntent.none();
    }

    final remainder = <String>[];
    final hits = <PlayConversationalIntentKind>{};
    for (final token in tokens) {
      // The social vocabulary is consulted first: a family word must never be
      // swallowed by the generic filler list ("bem" is wellbeing, not noise).
      final family = _families[token];
      if (family != null) {
        hits.add(family);
        continue;
      }
      if (_filler.contains(token)) continue;
      remainder.add(token);
    }

    // Anything the social vocabulary cannot explain means the user is asking
    // something real ("bom dia, tem evento sábado?").
    if (remainder.isNotEmpty || hits.isEmpty) {
      return const PlayConversationalIntent.none();
    }

    return PlayConversationalIntent._(
      kind: _kindFor(hits, tokens),
      meaningfulTokens: const <String>[],
    );
  }

  /// Final disambiguation of a turn whose tokens the vocabulary fully explains.
  ///
  /// Two corrections over the raw family tally:
  ///
  /// * a decision about what was just shown ("então vou tirar o dia de folga")
  ///   is positioning, not a wellbeing question;
  /// * a bare "bom"/"boa" (or "que bom") is an acknowledgement — only the full
  ///   "bom dia"/"boa noite" is a greeting.
  static PlayConversationalIntentKind _kindFor(
    Set<PlayConversationalIntentKind> hits,
    List<String> tokens,
  ) {
    if (_isPositioning(hits, tokens)) {
      return PlayConversationalIntentKind.positioning;
    }
    final onlyGreeting =
        hits.length == 1 &&
        hits.contains(PlayConversationalIntentKind.greeting);
    if (onlyGreeting &&
        !tokens.any(_dayPeriod.contains) &&
        tokens.any(_standaloneGreeting.contains)) {
      return PlayConversationalIntentKind.casual;
    }
    return _dominant(hits);
  }

  /// Whether the turn states a decision about what was just presented.
  ///
  /// A "folga"/"dormir" token is a decision on its own; a wellbeing word only
  /// becomes one when the turn carries a decision marker ("então"), so a real
  /// question ("tudo tranquilo?") keeps its register.
  static bool _isPositioning(
    Set<PlayConversationalIntentKind> hits,
    List<String> tokens,
  ) {
    if (hits.contains(PlayConversationalIntentKind.positioning)) return true;
    if (!hits.contains(PlayConversationalIntentKind.wellbeing)) return false;
    return tokens.any(_positioningMarkers.contains) &&
        tokens.any(_positioningResolutions.contains);
  }

  /// Disambiguates the families that appear together.
  ///
  /// "quem é você?" is identity, "o que você faz?" is capability — even though
  /// both carry the pronoun "você". The more specific the request, the higher
  /// it ranks.
  static PlayConversationalIntentKind _dominant(
    Set<PlayConversationalIntentKind> hits,
  ) {
    if (hits.contains(PlayConversationalIntentKind.identity)) {
      return PlayConversationalIntentKind.identity;
    }
    if (hits.contains(PlayConversationalIntentKind.capability)) {
      return PlayConversationalIntentKind.capability;
    }
    if (hits.contains(PlayConversationalIntentKind.thanks)) {
      return PlayConversationalIntentKind.thanks;
    }
    if (hits.contains(PlayConversationalIntentKind.farewell)) {
      return PlayConversationalIntentKind.farewell;
    }
    if (hits.contains(PlayConversationalIntentKind.positioning)) {
      return PlayConversationalIntentKind.positioning;
    }
    if (hits.contains(PlayConversationalIntentKind.casual)) {
      return PlayConversationalIntentKind.casual;
    }
    if (hits.contains(PlayConversationalIntentKind.wellbeing)) {
      return PlayConversationalIntentKind.wellbeing;
    }
    if (hits.contains(PlayConversationalIntentKind.smallTalk)) {
      return PlayConversationalIntentKind.smallTalk;
    }
    return PlayConversationalIntentKind.greeting;
  }
}
