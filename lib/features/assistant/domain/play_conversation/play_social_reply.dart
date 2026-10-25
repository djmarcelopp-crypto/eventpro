import '../../services/assistant_capabilities.dart';
import '../tool_registry/tool_registry.dart';
import 'play_conversational_intent.dart';
import 'play_positioning_context.dart';

/// Natural PT-BR replies for social turns.
///
/// The composer is deterministic: the same conversation state always produces
/// the same sentence. Where variety matters — the greeting that opens a
/// conversation, a "tudo bem?" — the variant rotates with [assistantTurns]
/// instead of randomness, so a repeated line never reads like a looping bot and
/// the behaviour stays testable. Where the user expects a fixed courtesy
/// ("valeu" → "Por nada!"), the reply is fixed on purpose.
///
/// It also owns the canonical greeting window, so the pipeline and the chat
/// screen can never diverge:
/// 05:00–11:59 → "Bom dia" · 12:00–17:59 → "Boa tarde" · 18:00–04:59 → "Boa noite".
class PlaySocialReplyComposer {
  const PlaySocialReplyComposer();

  /// How the assistant names itself. Kept as one constant because the identity
  /// must be identical wherever it appears — an introduction, an answer to
  /// "quem é você?" and the capability answer all say the same thing.
  static const String selfIntroduction =
      'Sou o DJ PRO AI, o assistente do OPPER PRO';

  /// Canonical time-of-day greeting. No exclamation mark: callers decide the
  /// punctuation that fits the sentence.
  static String greetingFor(DateTime now) {
    final hour = now.hour;
    if (hour >= _morningStart && hour < _afternoonStart) return 'Bom dia';
    if (hour >= _afternoonStart && hour < _eveningStart) return 'Boa tarde';
    return 'Boa noite';
  }

  static const int _morningStart = 5;
  static const int _afternoonStart = 12;
  static const int _eveningStart = 18;

  /// Composes the reply for [kind].
  ///
  /// The assistant presents itself exactly once per conversation: on the very
  /// first reply ([introduced] false) the introduction is prefixed to whatever
  /// the turn asks. After that it never introduces itself again — and the
  /// greeting rotates with [assistantTurns] instead of repeating verbatim.
  ///
  /// [capabilities] drives the identity/capability answers: the modules the DJ
  /// claims to handle come from the real tool registry, so a module that is not
  /// wired yet is never promised.
  String compose({
    required PlayConversationalIntentKind kind,
    required DateTime now,
    required bool introduced,
    required int assistantTurns,
    AssistantCapabilities capabilities = const AssistantCapabilities(),
    PlayPositioningContext? positioning,
  }) {
    final greeting = greetingFor(now);
    final variant = assistantTurns < 0 ? 0 : assistantTurns;
    final body = _body(
      kind: kind,
      variant: variant,
      introduced: introduced,
      greeting: greeting,
      capabilities: capabilities,
      positioning: positioning,
    );
    if (introduced) return body;
    return '$greeting! 👋 $selfIntroduction. $body';
  }

  String _body({
    required PlayConversationalIntentKind kind,
    required int variant,
    required bool introduced,
    required String greeting,
    required AssistantCapabilities capabilities,
    PlayPositioningContext? positioning,
  }) {
    switch (kind) {
      case PlayConversationalIntentKind.greeting:
        if (!introduced) return 'O que vamos resolver hoje?';
        return _pick(variant, <String>[
          '$greeting! 👋 Em que posso ajudar?',
          'Oi! 👋 Tudo bem? O que vamos resolver hoje?',
          'Oi de novo! 👋 Por onde começamos?',
        ]);

      case PlayConversationalIntentKind.wellbeing:
        return _pick(variant, <String>[
          'Tudo certo por aqui 😄 E com você? Quer consultar alguma coisa ou '
              'já vamos colocar a mão na massa?',
          'Tudo bem, obrigado! 😄 E do seu lado? Posso consultar algo para '
              'você?',
          'Por aqui tudo em ordem 😄 Me conta: o que você quer ver no OPPER PRO?',
        ]);

      case PlayConversationalIntentKind.identity:
        return _identityAnswer(capabilities);

      case PlayConversationalIntentKind.capability:
        return _capabilityAnswer(capabilities);

      case PlayConversationalIntentKind.thanks:
        return 'Por nada! 👍 Se precisar de mais alguma coisa, estou por aqui.';

      case PlayConversationalIntentKind.farewell:
        return 'Até mais! 👋 Qualquer coisa é só chamar.';

      case PlayConversationalIntentKind.smallTalk:
        return 'Sem problema! 👍 Quando precisar, é só falar.';

      case PlayConversationalIntentKind.casual:
        // CP-2 — laughter and acknowledgement are conversation, never a
        // capability report. The wording rotates so "kkkk" twice in a row does
        // not read like a looping bot.
        return _pick(variant, <String>[
          '😄 Que bom! Se precisar de mais alguma coisa, é só falar.',
          '😂 Pois é! Qualquer coisa, estou por aqui.',
          '👍 Show! Quando quiser ver algo no OPPER PRO, é só pedir.',
        ]);

      case PlayConversationalIntentKind.positioning:
        // CP-2 — the user decided something about what was shown. Cite the
        // active window only when the pipeline confirmed it is empty; otherwise
        // acknowledge without asserting availability we did not verify.
        final label = (positioning == null || positioning.isEmpty)
            ? null
            : positioning.windowLabel.trim();
        if (label != null) {
          return _pick(variant, <String>[
            '😂 Pois é! Pelo menos $label está tranquilo.',
            '😄 Boa! Então $label está livre.',
            '👍 Combinado! Aproveita, $label está tranquilo.',
          ]);
        }
        return _pick(variant, <String>[
          '😂 Pois é! Qualquer coisa, é só chamar.',
          '😄 Boa! Se precisar de algo, estou por aqui.',
          '👍 Combinado! Quando quiser, é só falar.',
        ]);

      case PlayConversationalIntentKind.none:
        // Never reached: the pipeline only asks for a social reply when the
        // resolver reported a social turn.
        return 'Certo. Quer que eu consulte algo no OPPER PRO?';
    }
  }

  /// "quem é você?" — the identity answer, listing only connected modules.
  static String _identityAnswer(AssistantCapabilities capabilities) {
    final clause = const PlayToolRegistry().abilitiesClause(capabilities);
    if (clause.isEmpty) {
      return 'Sou o assistente do OPPER PRO. Nesta configuração ainda não tenho '
          'consultas liberadas para você.';
    }
    return 'Posso te ajudar a cuidar da empresa: $clause. '
        'E outras informações conforme elas forem conectadas.';
  }

  /// "o que você sabe fazer?" — the capability answer, same source of truth.
  static String _capabilityAnswer(AssistantCapabilities capabilities) {
    final clause = const PlayToolRegistry().abilitiesClause(capabilities);
    if (clause.isEmpty) {
      return 'Cuido da parte operacional do OPPER PRO para você. Nesta '
          'configuração ainda não tenho consultas liberadas.';
    }
    return 'Cuido da parte operacional do OPPER PRO para você: $clause.';
  }

  static String _pick(int index, List<String> variants) {
    if (variants.isEmpty) return '';
    return variants[index % variants.length];
  }
}
