/// FEATURE-006 — suggested next step (never executed).
class DailyNextStep {
  const DailyNextStep({
    required this.id,
    required this.label,
    required this.reason,
  });

  final String id;
  final String label;
  final String reason;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'label': label,
    'reason': reason,
    'executes': false,
  };
}
