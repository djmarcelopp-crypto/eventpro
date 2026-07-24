/// FEATURE-009 — executive opportunity from known signals.
class ExecutiveOpportunity {
  const ExecutiveOpportunity({
    required this.id,
    required this.title,
    required this.reason,
    required this.origin,
  });

  final String id;
  final String title;
  final String reason;
  final String origin;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'reason': reason,
    'origin': origin,
  };
}
