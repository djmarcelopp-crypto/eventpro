import 'event_phase.dart';
import 'event_phase_kind.dart';

/// FEATURE-005 — root lifecycle entity (read-only).
class EventLifecycle {
  const EventLifecycle({
    required this.id,
    required this.currentPhase,
    required this.phases,
    this.client,
    this.event,
    this.correlationId,
    this.sessionId,
  });

  final String id;
  final EventPhaseKind currentPhase;
  final List<EventPhase> phases;
  final String? client;
  final String? event;
  final String? correlationId;
  final String? sessionId;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'currentPhase': currentPhase.labelPt,
    'phases': phases.map((p) => p.toDeterministicMap()).toList(),
    'client': client,
    'event': event,
    'correlationId': correlationId,
    'sessionId': sessionId,
    'changesPhase': false,
    'altersErp': false,
  };
}
