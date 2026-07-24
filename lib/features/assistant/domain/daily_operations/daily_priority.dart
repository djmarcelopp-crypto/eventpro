import 'daily_priority_level.dart';

/// FEATURE-006 — prioritized item with mandatory justification.
class DailyPriority {
  const DailyPriority({
    required this.id,
    required this.title,
    required this.level,
    required this.justification,
    this.relatedEvent,
  });

  final String id;
  final String title;
  final DailyPriorityLevel level;
  final String justification;
  final String? relatedEvent;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'level': level.labelPt,
    'justification': justification,
    'relatedEvent': relatedEvent,
  };
}
