/// FEATURE-009 — executive recommendation (never executed).
class ExecutiveRecommendation {
  const ExecutiveRecommendation({
    required this.id,
    required this.priority,
    required this.label,
    required this.reason,
    this.origin,
  });

  final String id;
  final int priority;
  final String label;
  final String reason;
  final String? origin;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'priority': priority,
    'label': label,
    'reason': reason,
    'origin': origin,
    'executes': false,
  };
}
