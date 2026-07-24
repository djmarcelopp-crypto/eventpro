import 'event_lifecycle_status.dart';
import 'event_phase_kind.dart';

/// FEATURE-005 — one lifecycle phase snapshot (immutable).
class EventPhase {
  const EventPhase({
    required this.kind,
    required this.status,
    required this.percent,
    this.risks = const [],
    this.dependencies = const [],
  });

  final EventPhaseKind kind;
  final EventLifecycleStatus status;
  final int percent;
  final List<String> risks;
  final List<String> dependencies;

  String get name => kind.titlePt;
  String get description => kind.descriptionPt;
  EventPhaseKind? get nextPhase => kind.nextPhase;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.labelPt,
    'name': name,
    'description': description,
    'status': status.labelPt,
    'percent': percent,
    'risks': risks,
    'dependencies': dependencies,
    'nextPhase': nextPhase?.labelPt,
    'executes': false,
    'changesPhase': false,
  };
}
