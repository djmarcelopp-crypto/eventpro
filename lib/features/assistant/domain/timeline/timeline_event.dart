import 'timeline_actor.dart';
import 'timeline_entry.dart';
import 'timeline_type.dart';

/// Structured request to append one [TimelineEntry] (never mutates ERP).
class TimelineEvent {
  const TimelineEvent({
    required this.type,
    required this.origin,
    required this.summary,
    required this.correlationId,
    this.relatedWorkflow,
    this.relatedGoal,
    this.relatedDraft,
    this.actor = TimelineActor.play,
  });

  final TimelineType type;
  final String origin;
  final String summary;
  final String correlationId;
  final String? relatedWorkflow;
  final String? relatedGoal;
  final String? relatedDraft;
  final TimelineActor actor;

  TimelineEntry toEntry({required String id, required DateTime timestamp}) {
    return TimelineEntry(
      id: id,
      correlationId: correlationId,
      timestamp: timestamp,
      origin: origin,
      type: type,
      summary: summary,
      relatedWorkflow: relatedWorkflow,
      relatedGoal: relatedGoal,
      relatedDraft: relatedDraft,
      actor: actor,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'type': type.labelPt,
    'origin': origin,
    'summary': summary,
    'correlationId': correlationId,
    'relatedWorkflow': relatedWorkflow,
    'relatedGoal': relatedGoal,
    'relatedDraft': relatedDraft,
    'actor': actor.labelPt,
    'executes': false,
    'persists': false,
  };
}
