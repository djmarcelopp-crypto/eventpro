import '../../domain/play_conversation/play_conversation.dart';
import '../../domain/play_synthesis/play_synthesis.dart';
import '../../domain/tool_registry/tool_registry.dart';
import '../../services/assistant_capabilities.dart';
import 'play_turn_state.dart';

/// CP-P4 — which voice answers the turn.
///
/// Holds the CP-2 speech precedence chain plus the conversational helpers it
/// needs, moved verbatim out of `PlayLocalPipeline`:
///
/// * the CP-2 `socialReply` computation (a turn the social vocabulary FULLY
///   explains is conversation first);
/// * `_composeCasualReply`, `_positioningContext`, `_relativeWindowLabel`,
///   `_greetingFor` and `_isCourtesyReply`.
///
/// Deliberately left where they were, because they are not part of the
/// precedence decision:
/// * `_composeReply` (the legacy structured composer) — it stays in the
///   pipeline and is reached through the [select] `composeStructured` callback,
///   so it is still evaluated **lazily**, only when no earlier voice answered;
/// * `_executionIsClear` and `_hasOperationalContextSignal`, which are read while
///   routing and recording the turn, not while choosing the reply.
///
/// No logic was rewritten: the moved bodies differ from the originals only by
/// `_field` → `field` renames and by receiving the state/clock explicitly.
class PlayReplySelector {
  const PlayReplySelector({required this.capabilities, required this.clock});

  final AssistantCapabilities capabilities;
  final DateTime Function() clock;

  /// CP-2 — the speech precedence of a turn, in this exact order:
  /// model → social → synthesis → casual → structured.
  ///
  /// [state] supplies the conversation counters and the last Agenda window;
  /// [composeStructured] is a lazy factory so the structured composer keeps
  /// running only when the chain actually reaches it.
  String select({
    required String? modelReplyText,
    required PlayConversationalIntent? socialIntent,
    required PlaySynthesisHandoff? synthesisHandoff,
    required bool isCasualTurn,
    required String folded,
    required PlayTurnState state,
    required String Function() composeStructured,
  }) {
    // CP-2 — a turn the social vocabulary FULLY explains ("kkkk", "show",
    // "que legal") is conversation first: the register wins over a coincidental
    // operational keyword match. A bare "show" is an acknowledgement, while
    // "show do Rancho amanhã" keeps leftover tokens and stays operational, so
    // the guard is what makes this safe.
    final socialReply = socialIntent != null && socialIntent.isSocial
        ? const PlaySocialReplyComposer().compose(
            kind: socialIntent.kind,
            now: clock(),
            introduced: state.assistantTurns > 0,
            assistantTurns: state.assistantTurns,
            capabilities: capabilities,
            positioning: _positioningContext(state),
          )
        : null;
    return modelReplyText ??
        socialReply ??
        (synthesisHandoff != null
            ? synthesisHandoff.replyText
            : isCasualTurn
            ? _composeCasualReply(folded, state)
            : composeStructured());
  }

  /// C5.5 / FEATURE-023 — conversational fallback for casual turns when the real
  /// model is unavailable. Never exposes intent classification, limitations,
  /// sources or the "no automatic action" report — those belong to the
  /// operational path.
  ///
  /// Introduces the assistant only on the first reply of a conversation. After
  /// that, a courteous acknowledgement gets a short natural answer instead of a
  /// fresh self-introduction.
  String _composeCasualReply(String folded, PlayTurnState state) {
    if (!capabilities.canPlayConversationalBase) {
      if (state.assistantTurns == 0) {
        return '${_greetingFor(clock())} Sou o DJ PRO AI, '
            'o assistente do OPPER PRO. '
            'Posso consultar agenda, orçamentos, clientes, estoque e contratos. '
            'Como posso ajudar?';
      }
      if (_isCourtesyReply(folded)) {
        return 'Por nada! 👍 Se precisar de mais alguma coisa, estou por aqui.';
      }
      return 'Certo. Quer que eu consulte algo no OPPER PRO?';
    }

    // FASE CONVERSACIONAL — a casual turn talks; it never reports on itself.
    // The assistant presents itself once per conversation and then answers like
    // a colleague, rotating the wording so a repeated "valeu" never reads like
    // a looping bot.
    const social = PlaySocialReplyComposer();
    final introduced = state.assistantTurns > 0;
    if (_isCourtesyReply(folded)) {
      return social.compose(
        kind: PlayConversationalIntentKind.thanks,
        now: clock(),
        introduced: introduced,
        assistantTurns: state.assistantTurns,
        capabilities: capabilities,
      );
    }
    if (!introduced) {
      // CP-1 — the opening promise comes from the registry too: no module is
      // offered before it is actually connected.
      final offer = const PlayToolRegistry().offerSentence(capabilities);
      return '${_greetingFor(clock())} 👋 '
          '${PlaySocialReplyComposer.selfIntroduction}. '
          '${offer.isEmpty ? 'Como posso ajudar?' : '$offer Como posso ajudar?'}';
    }
    // CP-1 — a casual turn with no content is answered from the real capability
    // catalogue: the DJ says what it can do about it instead of denying the
    // information exists.
    return const PlayConversationalFallback().compose(
      capabilities: capabilities,
      sourceText: folded,
    );
  }

  /// CP-2 — the context a positioning reply may cite, or null.
  ///
  /// Only built when the previous turn really queried the Agenda and the window
  /// came back empty, so "amanhã está tranquilo" is never said about a day the
  /// DJ never looked at.
  PlayPositioningContext? _positioningContext(PlayTurnState state) {
    if (!state.lastWindowClear) return null;
    final label = _relativeWindowLabel(state) ?? state.lastWindowLabel?.trim();
    if (label == null || label.isEmpty) return null;
    return PlayPositioningContext(windowLabel: label);
  }

  /// The user's own relative term when the window is today/tomorrow/yesterday,
  /// so the reply keeps the word the day was asked with ("e amanhã?" → "amanhã")
  /// instead of repeating the concrete date. Null for anything else, which
  /// falls back to the label the planner produced.
  String? _relativeWindowLabel(PlayTurnState state) {
    final from = state.lastWindowFrom;
    if (from == null) return null;
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(from.year, from.month, from.day);
    return switch (target.difference(today).inDays) {
      0 => 'hoje',
      1 => 'amanhã',
      -1 => 'ontem',
      _ => null,
    };
  }

  /// FEATURE-023 — greeting follows the local clock.
  ///
  /// Delegates the window to the conversational layer so the pipeline and the
  /// chat screen can never disagree about when "Bom dia" becomes "Boa tarde".
  static String _greetingFor(DateTime now) =>
      '${PlaySocialReplyComposer.greetingFor(now)}!';

  static bool _isCourtesyReply(String folded) {
    return RegExp(
      r'^(ok|okay|beleza|blz|valeu|obrigado|obrigada|muito obrigado|muito obrigada|'
      r'entendi|certo|ta bom|tá bom|ta certo|perfeito|show|legal|isso|isso mesmo|'
      r'combinado|de nada|por nada)\b',
    ).hasMatch(folded);
  }
}
