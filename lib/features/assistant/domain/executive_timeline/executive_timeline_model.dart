import 'timeline_entry.dart';
import 'timeline_section.dart';
import 'timeline_source.dart';

/// FEATURE-012 — consolidated executive timeline (read-only).
class ExecutiveTimeline {
  const ExecutiveTimeline({
    required this.id,
    required this.generatedAt,
    required this.entries,
    required this.sections,
    required this.sourcesUsed,
    this.empty = false,
  });

  final String id;
  final DateTime generatedAt;
  final List<TimelineEntry> entries;
  final List<TimelineSection> sections;
  final List<TimelineSource> sourcesUsed;
  final bool empty;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'entryCount': entries.length,
    'sectionCount': sections.length,
    'sourcesUsed': sourcesUsed.map((s) => s.name).toList(),
    'empty': empty,
    'executes': false,
    'altersErp': false,
    'createsTask': false,
    'schedulesAction': false,
    'createsFact': false,
    'firesSafeAction': false,
  };
}
