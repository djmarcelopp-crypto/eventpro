import 'event_lifecycle_status.dart';

/// FEATURE-005 — milestone along the event lifecycle.
class EventMilestone {
  const EventMilestone({
    required this.id,
    required this.title,
    required this.status,
  });

  final String id;
  final String title;
  final EventLifecycleStatus status;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'status': status.labelPt,
  };
}
