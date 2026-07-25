/// FEATURE-020 — construction counters (no PII).
class PlayTurnIntegrityObservation {
  const PlayTurnIntegrityObservation({
    required this.turnIntegrityReportsBuilt,
    required this.turnIntegrityConsistent,
    required this.turnIntegrityLimited,
    required this.turnIntegrityInconsistent,
    required this.turnIntegrityIssuesBuilt,
    required this.turnIntegrityErrors,
    required this.turnIntegrityWarnings,
    required this.turnIntegrityFallbacks,
    this.durationMs,
  });

  final int turnIntegrityReportsBuilt;
  final int turnIntegrityConsistent;
  final int turnIntegrityLimited;
  final int turnIntegrityInconsistent;
  final int turnIntegrityIssuesBuilt;
  final int turnIntegrityErrors;
  final int turnIntegrityWarnings;
  final int turnIntegrityFallbacks;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'turnIntegrityReportsBuilt': turnIntegrityReportsBuilt,
    'turnIntegrityConsistent': turnIntegrityConsistent,
    'turnIntegrityLimited': turnIntegrityLimited,
    'turnIntegrityInconsistent': turnIntegrityInconsistent,
    'turnIntegrityIssuesBuilt': turnIntegrityIssuesBuilt,
    'turnIntegrityErrors': turnIntegrityErrors,
    'turnIntegrityWarnings': turnIntegrityWarnings,
    'turnIntegrityFallbacks': turnIntegrityFallbacks,
    if (durationMs != null) 'durationMs': durationMs,
  };
}
