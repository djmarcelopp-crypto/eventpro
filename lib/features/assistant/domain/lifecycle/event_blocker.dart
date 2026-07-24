/// FEATURE-005 — blocker with mandatory justification.
class EventBlocker {
  const EventBlocker({
    required this.id,
    required this.title,
    required this.reason,
    this.severity = 'ATTENTION',
  });

  final String id;
  final String title;
  final String reason;
  final String severity;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'reason': reason,
    'severity': severity,
  };
}
