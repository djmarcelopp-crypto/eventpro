import 'event_health.dart';
import 'event_next_action.dart';
import 'event_phase_kind.dart';
import 'event_progress.dart';

/// FEATURE-005 — human-readable lifecycle summary.
class LifecycleSummary {
  const LifecycleSummary({
    required this.headline,
    required this.currentPhase,
    required this.progress,
    required this.health,
    required this.nextAction,
    this.client,
    this.event,
    this.blockerCount = 0,
    this.riskCount = 0,
    this.pendingCount = 0,
  });

  final String headline;
  final EventPhaseKind currentPhase;
  final EventProgress progress;
  final EventHealth health;
  final EventNextAction nextAction;
  final String? client;
  final String? event;
  final int blockerCount;
  final int riskCount;
  final int pendingCount;

  Map<String, Object?> toDeterministicMap() => {
    'headline': headline,
    'currentPhase': currentPhase.labelPt,
    'progress': progress.toDeterministicMap(),
    'health': health.toDeterministicMap(),
    'nextAction': nextAction.toDeterministicMap(),
    'client': client,
    'event': event,
    'blockerCount': blockerCount,
    'riskCount': riskCount,
    'pendingCount': pendingCount,
    'executes': false,
    'altersErp': false,
  };
}
