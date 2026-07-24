/// FEATURE-012 — temporal anchor (date + time) for ordering.
class TimelineMoment {
  const TimelineMoment({required this.at});

  final DateTime at;

  String get dateKey => at.toUtc().toIso8601String().substring(0, 10);
  String get timeKey => at.toUtc().toIso8601String().substring(11, 19);

  Map<String, Object?> toDeterministicMap() => {
    'at': at.toUtc().toIso8601String(),
    'dateKey': dateKey,
    'timeKey': timeKey,
  };
}
