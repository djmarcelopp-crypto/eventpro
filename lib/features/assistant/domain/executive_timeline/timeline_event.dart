import 'timeline_source.dart';

/// FEATURE-012 — referenced fact from a source module (echo only).
class TimelineEvent {
  const TimelineEvent({
    required this.id,
    required this.label,
    required this.source,
  });

  final String id;
  final String label;
  final TimelineSource source;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'labelLength': label.length,
    'source': source.name,
    'createsFact': false,
  };
}
