/// Structured reason supporting a plan decision.
class DecisionReason {
  const DecisionReason({
    required this.id,
    required this.statement,
    this.evidenceIds = const [],
  });

  final String id;
  final String statement;
  final List<String> evidenceIds;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'statement': statement,
    'evidenceIds': evidenceIds,
    'invented': false,
  };
}
