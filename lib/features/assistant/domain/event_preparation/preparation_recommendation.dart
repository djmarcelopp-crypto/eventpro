/// FEATURE-008 — prioritized recommendation (never executed).
class PreparationRecommendation {
  const PreparationRecommendation({
    required this.id,
    required this.priority,
    required this.label,
    required this.reason,
  });

  final String id;
  final int priority;
  final String label;
  final String reason;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'priority': priority,
    'label': label,
    'reason': reason,
    'executes': false,
  };
}
