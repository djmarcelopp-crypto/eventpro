import 'timeline_entry.dart';
import 'timeline_moment.dart';

/// FEATURE-012 — grouped slice of the timeline (e.g. by day).
class TimelineSection {
  const TimelineSection({
    required this.id,
    required this.label,
    required this.moment,
    required this.entries,
  });

  final String id;
  final String label;
  final TimelineMoment moment;
  final List<TimelineEntry> entries;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'label': label,
    'moment': moment.toDeterministicMap(),
    'entryCount': entries.length,
  };
}
