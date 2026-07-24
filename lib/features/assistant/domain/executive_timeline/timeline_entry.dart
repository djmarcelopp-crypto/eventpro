import 'timeline_entry_status.dart';
import 'timeline_event.dart';
import 'timeline_moment.dart';
import 'timeline_priority.dart';
import 'timeline_source.dart';

/// FEATURE-012 — single chronological entry (never mutates source data).
class TimelineEntry {
  const TimelineEntry({
    required this.id,
    required this.title,
    required this.description,
    required this.source,
    required this.moment,
    required this.status,
    required this.priority,
    this.event,
  });

  final String id;
  final String title;
  final String description;
  final TimelineSource source;
  final TimelineMoment moment;
  final TimelineEntryStatus status;
  final TimelinePriority priority;
  final TimelineEvent? event;

  String get dedupeKey =>
      '${source.name}|${moment.at.toUtc().toIso8601String()}|$title';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'titleLength': title.length,
    'descriptionLength': description.length,
    'source': source.name,
    'moment': moment.toDeterministicMap(),
    'status': status.labelPt,
    'priority': priority.labelPt,
    'mutatesSource': false,
  };
}
