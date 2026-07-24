/// FEATURE-010 — classified intent handed to the planner.
class PlayIntent {
  const PlayIntent({
    required this.id,
    required this.sourceText,
    required this.intentTypeName,
    this.confidenceScore = 0,
  });

  final String id;
  final String sourceText;
  final String intentTypeName;
  final double confidenceScore;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'intentTypeName': intentTypeName,
    'confidenceScore': confidenceScore,
    'sourceLength': sourceText.length,
    // never logs raw message content
  };
}
