/// FEATURE-008 — readiness status for a preparation item (always justified).
enum PreparationStatus { ready, attention, blocked, unknown }

extension PreparationStatusLabel on PreparationStatus {
  String get labelPt => switch (this) {
    PreparationStatus.ready => 'READY',
    PreparationStatus.attention => 'ATTENTION',
    PreparationStatus.blocked => 'BLOCKED',
    PreparationStatus.unknown => 'UNKNOWN',
  };

  /// Score contribution when status is known (UNKNOWN excluded from average).
  int get readinessPoints => switch (this) {
    PreparationStatus.ready => 100,
    PreparationStatus.attention => 55,
    PreparationStatus.blocked => 0,
    PreparationStatus.unknown => 0,
  };
}
