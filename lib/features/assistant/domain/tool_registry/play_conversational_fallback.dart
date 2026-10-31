import '../../services/assistant_capabilities.dart';
import 'play_tool_registry.dart';

/// What the DJ PRO AI says when a turn produced nothing to answer with.
///
/// CP-1 replaces the generic "Ainda não tenho essa informação por aqui" with a
/// reply built from the **real** capability catalogue:
///
/// * if a tool could serve the turn, the DJ never claims the information does
///   not exist — it says what it can do about it;
/// * a module that is not connected yet is named as such, instead of implying
///   the data is absent from the company;
/// * whatever the case, the sentence ends with what the DJ can actually do
///   right now, derived from the enabled capabilities.
///
/// The class only phrases. It never queries, never writes and never asserts
/// that something was executed.
class PlayConversationalFallback {
  const PlayConversationalFallback({this._registry = const PlayToolRegistry()});

  final PlayToolRegistry _registry;

  /// Builds the fallback for [sourceText] under [capabilities].
  String compose({
    required AssistantCapabilities capabilities,
    String? sourceText,
  }) {
    final offer = _registry.offerSentence(capabilities);

    final text = sourceText?.trim() ?? '';
    if (text.isNotEmpty) {
      final match = _registry.match(text);
      if (match != null) {
        final enabled = match.tool.capability.isEnabled(capabilities);
        if (enabled) {
          // The capability exists: denying it would be a lie. Say what the DJ
          // can do about it instead.
          final where = PlayToolRegistry.moduleInPhrase(match.tool.module);
          return 'Isso eu consigo verificar $where — só não consegui montar a '
              'resposta agora.${offer.isEmpty ? '' : ' $offer'}';
        }
        // The topic is known but the tool is off in this build.
        return 'Essa consulta ainda não está conectada ao DJ.'
            '${offer.isEmpty ? '' : ' $offer'}';
      }

      final pending = _registry.matchPendingTopic(text);
      if (pending != null) {
        return '${PlayToolRegistry.disconnectedSentence(pending)}, então essa '
            'informação específica eu ainda não tenho.'
            '${offer.isEmpty ? '' : ' $offer'}';
      }
    }

    if (offer.isEmpty) {
      return 'Não entendi o que você precisa por aqui. Pode reformular?';
    }
    return 'Não entendi o que você precisa. $offer';
  }

  /// Sentences only this fallback produces, whatever the turn was.
  ///
  /// The behaviour tests use them to detect "the reply carried no content",
  /// which is asserted explicitly instead of against one frozen string — the
  /// wording can evolve without breaking the guarantee.
  static const List<String> anchors = [
    'não consegui montar a resposta agora',
    'ainda não está conectado ao dj',
    'não entendi o que você precisa',
    'pode reformular',
  ];

  /// Whether [text] is a fallback sentence rather than an answer.
  static bool isFallback(String text) {
    final folded = text.trim().toLowerCase();
    if (folded.isEmpty) return false;
    for (final anchor in anchors) {
      if (folded.contains(anchor)) return true;
    }
    return false;
  }

  /// Whether [text] is the canned self-introduction / courtesy line instead of
  /// an answer to what was asked.
  ///
  /// Existe para o caso em que o cérebro JÁ respondeu a pergunta do turno e a
  /// camada local, por não reconhecer o assunto, cairia na apresentação
  /// ("Sou o DJ PRO AI..."). Apresentar-se no lugar de responder é o mesmo
  /// problema de um fallback: a pergunta fica sem resposta.
  static bool isIntroduction(String text) {
    final folded = text.trim().toLowerCase();
    if (folded.isEmpty) return false;
    return folded.contains('sou o dj pro ai') ||
        folded.startsWith('por nada!') ||
        folded.contains('quer que eu consulte algo no opper pro');
  }
}
