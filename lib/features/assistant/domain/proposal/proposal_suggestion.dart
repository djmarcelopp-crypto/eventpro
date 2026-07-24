/// FEATURE-004 — intelligent clarifying question (never answers for the client).
class ProposalSuggestion {
  const ProposalSuggestion({
    required this.id,
    required this.question,
    required this.relatedField,
  });

  final String id;
  final String question;
  final String relatedField;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'question': question,
    'relatedField': relatedField,
  };
}
