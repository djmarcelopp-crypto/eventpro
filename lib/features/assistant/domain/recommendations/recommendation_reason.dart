/// CP-6 — why the PLAY generated a recommendation (read-only evidence links).
class RecommendationReason {
  const RecommendationReason({
    required this.origin,
    required this.confidence,
    this.relatedContext = const [],
    this.relatedMemory = const [],
    this.relatedTimeline = const [],
    this.relatedWorkflow = const [],
  });

  final String origin;
  final double confidence;
  final List<String> relatedContext;
  final List<String> relatedMemory;
  final List<String> relatedTimeline;
  final List<String> relatedWorkflow;

  Map<String, Object?> toDeterministicMap() => {
    'origin': origin,
    'confidence': confidence,
    'relatedContext': relatedContext,
    'relatedMemory': relatedMemory,
    'relatedTimeline': relatedTimeline,
    'relatedWorkflow': relatedWorkflow,
    'executes': false,
  };
}
