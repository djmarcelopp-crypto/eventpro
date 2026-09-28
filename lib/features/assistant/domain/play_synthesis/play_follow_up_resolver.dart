import '../../utils/assistant_text_normalizer.dart';
import 'play_follow_up_context.dart';

/// FEATURE-024 — what a follow-up asks for.
enum PlayFollowUpKind {
  /// The resolver answered from the previous turn's records.
  answer,

  /// The turn asks for what comes *after* a referenced event. The resolver
  /// cannot know that from the presented page alone, so it hands the instant to
  /// the caller, which queries the agenda tools.
  nextAfter,
}

/// FEATURE-024 — deterministic resolution of an anaphoric follow-up.
class PlayFollowUpResolution {
  const PlayFollowUpResolution({
    required this.replyText,
    this.referencedIndex,
    this.kind = PlayFollowUpKind.answer,
    this.afterInstant,
    this.afterTitle,
  });

  final String replyText;

  /// Item the turn settled on, persisted so the next follow-up keeps the thread.
  final int? referencedIndex;

  final PlayFollowUpKind kind;

  /// For [PlayFollowUpKind.nextAfter]: the instant to search from.
  final DateTime? afterInstant;

  /// For [PlayFollowUpKind.nextAfter]: the event the question is anchored on.
  final String? afterTitle;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'replyLength': replyText.length,
    'referencedIndex': referencedIndex,
    'hasAfterInstant': afterInstant != null,
  };
}

/// FEATURE-024 — resolves follow-ups that depend on the previous turn's records
/// ("qual é o primeiro?", "que horas termina?", "onde é o aniversário?").
///
/// Pure and deterministic: every value comes from the allowlisted records the
/// previous turn really returned. Nothing is inferred, nothing is invented —
/// when a fact is absent the resolver says so.
///
/// Deliberately narrow: only short, clearly anaphoric turns are handled. A new
/// question ("e amanhã?", "como está minha agenda?") is never intercepted here;
/// it keeps flowing through the normal plan → query → reply pipeline.
class PlayFollowUpResolver {
  const PlayFollowUpResolver();

  /// Max length (raw chars) for a turn to be considered a follow-up reference.
  static const int maxFollowUpLength = 60;

  PlayFollowUpResolution? resolve(
    String sourceText,
    PlayFollowUpContext? context,
  ) {
    if (context == null || context.isEmpty) return null;
    final raw = sourceText.trim();
    if (raw.isEmpty || raw.length > maxFollowUpLength) return null;
    final folded = AssistantTextNormalizer.fold(raw);

    final ordinal = _ordinalIndex(folded);
    if (ordinal != null) return _resolveOrdinal(context, ordinal);

    // "e depois desse evento?" / "o que tem depois disso?" — anchored on the
    // event the conversation is about; the caller queries what comes next.
    if (_asksNext(folded)) return _resolveNext(context, folded);

    if (_asksEndTime(folded)) return _resolveEndTime(context, folded);
    if (_asksTime(folded)) return _resolveTime(context, folded);
    if (_asksPlace(folded)) return _resolvePlace(context, folded);

    // "e esse evento?" / "me fala sobre ele" — details of the current item.
    // Last resort: a more specific question above already claimed the turn.
    if (_asksAboutCurrent(folded)) return _resolveCurrent(context, folded);
    return null;
  }

  // --------------------------------------------------------------- answers

  /// Asks for the next event after the referenced one. The instant is handed to
  /// the caller: only a real query can know what comes next.
  PlayFollowUpResolution _resolveNext(
    PlayFollowUpContext context,
    String folded,
  ) {
    final index = _targetIndex(context, folded);
    if (index == null) {
      return const PlayFollowUpResolution(
        replyText: 'Depois de qual evento você quer ver?',
      );
    }
    final item = context.items[index];
    final anchor = item.end ?? item.start;
    if (anchor == null) {
      return PlayFollowUpResolution(
        replyText:
            'Não tenho o horário de ${item.title} para saber o que vem depois.',
        referencedIndex: index,
      );
    }
    return PlayFollowUpResolution(
      replyText: '',
      referencedIndex: index,
      kind: PlayFollowUpKind.nextAfter,
      afterInstant: anchor,
      afterTitle: item.title,
    );
  }

  PlayFollowUpResolution _resolveCurrent(
    PlayFollowUpContext context,
    String folded,
  ) {
    final index = _targetIndex(context, folded);
    if (index == null) {
      return const PlayFollowUpResolution(
        replyText: 'Sobre qual evento você quer saber?',
      );
    }
    final item = context.items[index];
    final parts = <String>[];
    final start = _time(item.start);
    if (start != null) parts.add('começa às $start');
    final end = _time(item.end);
    if (end != null) parts.add('termina às $end');
    final place = item.placeLabel;
    if (place != null) parts.add('é em $place');

    if (parts.isEmpty) {
      return PlayFollowUpResolution(
        replyText:
            'Ainda não tenho horário nem local cadastrados para ${item.title}.',
        referencedIndex: index,
      );
    }
    return PlayFollowUpResolution(
      replyText: '${item.title} ${parts.join(', ')}.',
      referencedIndex: index,
    );
  }

  PlayFollowUpResolution _resolveOrdinal(
    PlayFollowUpContext context,
    int index,
  ) {
    final item = context.itemAt(index);
    if (item == null) {
      return const PlayFollowUpResolution(
        replyText:
            'Não tenho esse item na lista que apresentei. Quer que eu consulte de novo?',
      );
    }
    final label = _ordinalLabel(index);
    final when = _time(item.start);
    final place = item.placeLabel;
    final buffer = StringBuffer('O $label é ${item.title}');
    if (when != null) buffer.write(', às $when');
    if (place != null) buffer.write(' — $place');
    buffer.write('.');
    return PlayFollowUpResolution(
      replyText: buffer.toString(),
      referencedIndex: index,
    );
  }

  PlayFollowUpResolution _resolveEndTime(
    PlayFollowUpContext context,
    String folded,
  ) {
    final index = _targetIndex(context, folded);
    if (index == null) {
      return const PlayFollowUpResolution(
        replyText: 'De qual deles você quer saber o horário de término?',
      );
    }
    final item = context.items[index];
    final end = _time(item.end);
    if (end == null) {
      return PlayFollowUpResolution(
        replyText:
            'Ainda não tenho o horário de término de ${item.title} cadastrado.',
        referencedIndex: index,
      );
    }
    return PlayFollowUpResolution(
      replyText: '${item.title} termina às $end.',
      referencedIndex: index,
    );
  }

  /// FEATURE-024/FASE CONVERSACIONAL — a bare "que horas?" is the most natural
  /// way to ask about the item the conversation is already on. Answered from the
  /// same allowlisted record: start, end, or both — never invented.
  PlayFollowUpResolution _resolveTime(
    PlayFollowUpContext context,
    String folded,
  ) {
    final index = _targetIndex(context, folded);
    if (index == null) {
      return const PlayFollowUpResolution(
        replyText: 'De qual evento você quer saber o horário?',
      );
    }
    final item = context.items[index];
    final start = _time(item.start);
    final end = _time(item.end);
    if (start == null && end == null) {
      return PlayFollowUpResolution(
        replyText: 'Ainda não tenho o horário de ${item.title} cadastrado.',
        referencedIndex: index,
      );
    }
    final buffer = StringBuffer(item.title);
    if (start != null && end != null) {
      buffer.write(' é das $start às $end');
    } else if (start != null) {
      buffer.write(' começa às $start');
    } else {
      buffer.write(' termina às $end');
    }
    buffer.write('.');
    return PlayFollowUpResolution(
      replyText: buffer.toString(),
      referencedIndex: index,
    );
  }

  PlayFollowUpResolution _resolvePlace(
    PlayFollowUpContext context,
    String folded,
  ) {    final index = _targetIndex(context, folded);
    if (index == null) {
      return const PlayFollowUpResolution(
        replyText: 'De qual deles você quer saber o local?',
      );
    }
    final item = context.items[index];
    final place = item.placeLabel;
    if (place == null) {
      return PlayFollowUpResolution(
        replyText: 'O local de ${item.title} ainda não está cadastrado.',
        referencedIndex: index,
      );
    }
    return PlayFollowUpResolution(
      replyText: '${item.title} é em $place.',
      referencedIndex: index,
    );
  }

  // --------------------------------------------------------------- helpers

  /// Item the turn refers to: explicit name first, then the thread's current
  /// item, then a single unambiguous record.
  static int? _targetIndex(PlayFollowUpContext context, String folded) {
    final byName = _indexByName(context, folded);
    if (byName != null) return byName;
    final referenced = context.lastReferencedIndex;
    if (referenced != null && referenced < context.items.length) {
      return referenced;
    }
    if (context.items.length == 1) return 0;
    return null;
  }

  static int? _indexByName(PlayFollowUpContext context, String folded) {
    int? loose;
    for (var i = 0; i < context.items.length; i++) {
      final title = AssistantTextNormalizer.fold(context.items[i].title).trim();
      if (title.isEmpty) continue;
      if (folded.contains(title)) return i;
      if (loose != null) continue;
      for (final token in title.split(RegExp(r'[^a-z0-9]+'))) {
        if (token.length < 4) continue;
        if (folded.contains(token)) {
          loose = i;
          break;
        }
      }
    }
    return loose;
  }

  static bool _asksNext(String folded) {
    return folded.contains('depois desse') ||
        folded.contains('depois dessa') ||
        folded.contains('depois disso') ||
        folded.contains('depois do evento') ||
        folded.contains('depois da evento') ||
        folded.contains('depois dele') ||
        folded.contains('depois dela') ||
        folded.contains('o que tem depois') ||
        folded.contains('o que vem depois') ||
        RegExp(r'^(e|mas)\s+depois\b').hasMatch(folded) ||
        folded == 'depois' ||
        folded == 'e depois' ||
        folded.contains('proximo depois') ||
        folded.contains('depois do proximo');
  }

  static bool _asksAboutCurrent(String folded) {
    return folded.contains('esse evento') ||
        folded.contains('este evento') ||
        folded.contains('essa evento') ||
        folded.contains('desse evento') ||
        folded.contains('sobre ele') ||
        folded.contains('sobre ela') ||
        folded.contains('e esse') ||
        folded.contains('e esta') ||
        folded.contains('e este');
  }

  static bool _asksEndTime(String folded) {
    return folded.contains('que horas termina') ||
        folded.contains('que horas acaba') ||
        folded.contains('que horas encerra') ||
        folded.contains('ate que horas') ||
        folded.contains('termina que horas') ||
        folded.contains('acaba que horas');
  }

  /// "que horas?" / "qual o horário?" / "a que horas?" — the time of the item
  /// the thread is on. Deliberately short-turn only: a real question that
  /// carries its own subject keeps the normal pipeline.
  static bool _asksTime(String folded) {
    if (folded.split(RegExp(r'\s+')).length > 6) return false;
    return RegExp(
      r'^(e\s+)?(a\s+)?(que|qual)\s+(horas|horário|horario)\b',
    ).hasMatch(folded);
  }

  static bool _asksPlace(String folded) {
    if (RegExp(r'\bonde\b').hasMatch(folded)) return true;
    if (folded.contains('qual o local') || folded.contains('qual e o local')) {
      return true;
    }
    if (folded.contains('qual o endereco') ||
        folded.contains('qual e o endereco')) {
      return true;
    }
    return folded.contains('tem endereco') ||
        folded.contains('tem local') ||
        folded.contains('esta sem endereco') ||
        folded.contains('esta sem local');
  }

  static int? _ordinalIndex(String folded) {
    const ordinals = <String, int>{
      'primeiro': 0,
      'primeira': 0,
      'segundo': 1,
      'segunda': 1,
      'terceiro': 2,
      'terceira': 2,
    };
    // Only a short reference counts, so a real question that happens to mention
    // an ordinal ("qual o segundo orçamento do Cliente X?") keeps the pipeline.
    if (folded.split(RegExp(r'\s+')).length > 7) return null;
    for (final entry in ordinals.entries) {
      if (RegExp('\\b${entry.key}\\b').hasMatch(folded)) return entry.value;
    }
    return null;
  }

  static String _ordinalLabel(int index) => switch (index) {
    0 => 'primeiro',
    1 => 'segundo',
    2 => 'terceiro',
    _ => 'próximo',
  };

  static String? _time(DateTime? value) {
    if (value == null) return null;
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
