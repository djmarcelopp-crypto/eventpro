/// FEATURE-005 — single prioritized next action (never executed).
class EventNextAction {
  const EventNextAction({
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
