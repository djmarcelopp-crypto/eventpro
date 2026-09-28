/// C4 — natural clarification question for the user.
class PlaySynthesisFollowUp {
  const PlaySynthesisFollowUp({required this.id, required this.question});

  final String id;
  final String question;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'questionLength': question.length,
  };
}
