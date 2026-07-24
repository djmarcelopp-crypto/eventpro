import 'play_module_result.dart';
import 'play_plan.dart';

/// FEATURE-010 — outcome of orchestrated read-only module consultations.
class PlayExecution {
  const PlayExecution({
    required this.id,
    required this.plan,
    required this.results,
    required this.startedAt,
    required this.finishedAt,
    required this.totalDurationMs,
  });

  final String id;
  final PlayPlan plan;
  final List<PlayModuleResult> results;
  final DateTime startedAt;
  final DateTime finishedAt;
  final int totalDurationMs;

  List<String> get modulesExecuted => results
      .where((r) => r.ok)
      .map((r) => r.module.id)
      .toList(growable: false);

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'planKind': plan.kind.labelPt,
    'modulesExecuted': modulesExecuted,
    'resultCount': results.length,
    'totalDurationMs': totalDurationMs,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'finishedAt': finishedAt.toUtc().toIso8601String(),
    'executesActions': false,
    'altersErp': false,
    'createsTask': false,
    'firesSafeAction': false,
  };
}
