import 'play_module_id.dart';

/// FEATURE-010 — one planned module consultation step.
class PlayStep {
  const PlayStep({
    required this.id,
    required this.module,
    required this.order,
    this.parallelGroup,
  });

  final String id;
  final PlayModuleId module;
  final int order;
  final int? parallelGroup;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'module': module.id,
    'order': order,
    'parallelGroup': parallelGroup,
  };
}
