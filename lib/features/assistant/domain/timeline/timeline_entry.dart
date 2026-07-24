import 'timeline_actor.dart';
import 'timeline_type.dart';

/// CP-3 — single append-only operational timeline entry.
class TimelineEntry {
  const TimelineEntry({
    required this.id,
    required this.correlationId,
    required this.timestamp,
    required this.origin,
    required this.type,
    required this.summary,
    this.relatedWorkflow,
    this.relatedGoal,
    this.relatedDraft,
    this.actor = TimelineActor.play,
  });

  final String id;
  final String correlationId;
  final DateTime timestamp;
  final String origin;
  final TimelineType type;
  final String summary;
  final String? relatedWorkflow;
  final String? relatedGoal;
  final String? relatedDraft;
  final TimelineActor actor;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'correlationId': correlationId,
    'timestamp': timestamp.toUtc().toIso8601String(),
    'origin': origin,
    'type': type.labelPt,
    'summary': summary,
    'relatedWorkflow': relatedWorkflow,
    'relatedGoal': relatedGoal,
    'relatedDraft': relatedDraft,
    'actor': actor.labelPt,
    'executes': false,
    'persists': false,
  };
}
