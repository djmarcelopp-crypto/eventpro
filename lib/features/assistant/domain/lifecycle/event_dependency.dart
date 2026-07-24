/// FEATURE-005 — dependency between known facts (never fictional).
class EventDependency {
  const EventDependency({
    required this.id,
    required this.from,
    required this.to,
    required this.reason,
  });

  final String id;
  final String from;
  final String to;
  final String reason;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'from': from,
    'to': to,
    'reason': reason,
  };
}
