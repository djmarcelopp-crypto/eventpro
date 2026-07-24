import 'event_health_level.dart';

/// FEATURE-005 — health assessment based on known risks/blockers only.
class EventHealth {
  const EventHealth({
    required this.level,
    required this.score,
    required this.basis,
  });

  final EventHealthLevel level;
  final int score;
  final List<String> basis;

  Map<String, Object?> toDeterministicMap() => {
    'level': level.labelPt,
    'score': score,
    'basis': basis,
  };
}
