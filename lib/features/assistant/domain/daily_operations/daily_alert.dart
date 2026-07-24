/// FEATURE-006 — operational alert for the day (read-only).
class DailyAlert {
  const DailyAlert({
    required this.id,
    required this.title,
    required this.reason,
    this.severity = 'ATTENTION',
    this.relatedEvent,
  });

  final String id;
  final String title;
  final String reason;
  final String severity;
  final String? relatedEvent;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'reason': reason,
    'severity': severity,
    'relatedEvent': relatedEvent,
  };
}
