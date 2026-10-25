/// FEATURE-023 — one completed turn of the PLAY conversation, in the exact
/// shape the model must see it on the next turn.
///
/// The request builder used to send only `[system, user]`, so every turn looked
/// like the first one: the model lost the thread and reintroduced itself. This
/// value carries the previous turns so the model answers follow-ups with real
/// continuity.
///
/// [userBlock] is the serialized OPPER PRO context (`Contexto do OPPER PRO: …` +
/// `Pergunta do usuário: …`) that was actually sent for that turn — never the
/// raw user text alone, so the previous grounded records stay available for
/// anaphoric follow-ups ("onde é o aniversário?", "que horas termina?").
/// [assistantText] is the reply the user actually received.
class PlayModelConversationTurn {
  const PlayModelConversationTurn({
    required this.userBlock,
    required this.assistantText,
  });

  final String userBlock;
  final String assistantText;

  bool get isEmpty => userBlock.trim().isEmpty && assistantText.trim().isEmpty;

  Map<String, Object?> toDeterministicMap() => {
    'hasUserBlock': userBlock.trim().isNotEmpty,
    'hasAssistantText': assistantText.trim().isNotEmpty,
  };
}
