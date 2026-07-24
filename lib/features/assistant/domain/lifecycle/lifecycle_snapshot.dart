import 'event_blocker.dart';
import 'event_dependency.dart';
import 'event_health.dart';
import 'event_lifecycle.dart';
import 'event_milestone.dart';
import 'event_next_action.dart';
import 'event_progress.dart';
import 'event_risk.dart';
import 'lifecycle_summary.dart';
import 'lifecycle_timeline.dart';

/// FEATURE-005 — consolidated lifecycle snapshot (in-memory, read-only).
class LifecycleSnapshot {
  const LifecycleSnapshot({
    required this.lifecycle,
    required this.progress,
    required this.health,
    required this.timeline,
    required this.blockers,
    required this.dependencies,
    required this.milestones,
    required this.risks,
    required this.nextAction,
    required this.summary,
    required this.pendingItems,
    required this.generatedAt,
  });

  final EventLifecycle lifecycle;
  final EventProgress progress;
  final EventHealth health;
  final LifecycleTimeline timeline;
  final List<EventBlocker> blockers;
  final List<EventDependency> dependencies;
  final List<EventMilestone> milestones;
  final List<EventRisk> risks;
  final EventNextAction nextAction;
  final LifecycleSummary summary;
  final List<String> pendingItems;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'lifecycle': lifecycle.toDeterministicMap(),
    'progress': progress.toDeterministicMap(),
    'health': health.toDeterministicMap(),
    'timeline': timeline.toDeterministicMap(),
    'blockers': blockers.length,
    'dependencies': dependencies.length,
    'milestones': milestones.length,
    'risks': risks.length,
    'nextAction': nextAction.toDeterministicMap(),
    'summary': summary.toDeterministicMap(),
    'pendingItems': pendingItems.length,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'changesPhase': false,
    'movesWorkflow': false,
    'createsTask': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}
