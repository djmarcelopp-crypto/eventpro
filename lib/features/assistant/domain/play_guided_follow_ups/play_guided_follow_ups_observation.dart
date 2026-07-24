/// FEATURE-017 — construction metrics (no PII / prompt text).
class PlayGuidedFollowUpsObservation {
  const PlayGuidedFollowUpsObservation({
    required this.guidedFollowUpSetsBuilt,
    required this.guidedFollowUpsBuilt,
    required this.guidedFollowUpDuplicatesCollapsed,
    required this.guidedFollowUpLimitedSets,
    required this.guidedFollowUpEmptySets,
    required this.guidedFollowUpFallbacks,
    this.durationMs = 0,
  });

  final int guidedFollowUpSetsBuilt;
  final int guidedFollowUpsBuilt;
  final int guidedFollowUpDuplicatesCollapsed;
  final int guidedFollowUpLimitedSets;
  final int guidedFollowUpEmptySets;
  final int guidedFollowUpFallbacks;
  final int durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'guidedFollowUpSetsBuilt': guidedFollowUpSetsBuilt,
    'guidedFollowUpsBuilt': guidedFollowUpsBuilt,
    'guidedFollowUpDuplicatesCollapsed': guidedFollowUpDuplicatesCollapsed,
    'guidedFollowUpLimitedSets': guidedFollowUpLimitedSets,
    'guidedFollowUpEmptySets': guidedFollowUpEmptySets,
    'guidedFollowUpFallbacks': guidedFollowUpFallbacks,
    'durationMs': durationMs,
    'logsMessageContent': false,
  };
}
