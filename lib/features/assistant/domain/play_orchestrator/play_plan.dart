import 'play_plan_kind.dart';
import 'play_step.dart';

/// FEATURE-010 — execution plan (modules never duplicated).
class PlayPlan {
  const PlayPlan({
    required this.id,
    required this.kind,
    required this.steps,
    this.reason = '',
  });

  final String id;
  final PlayPlanKind kind;
  final List<PlayStep> steps;
  final String reason;

  List<String> get moduleIds =>
      steps.map((s) => s.module.id).toList(growable: false);

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.labelPt,
    'steps': steps.map((s) => s.toDeterministicMap()).toList(),
    'moduleCount': steps.length,
    'reason': reason,
    'executesActions': false,
  };
}
