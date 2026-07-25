/// FEATURE-021 — construction counters (no PII / no raw text).
class PlayGroundedContextPackObservation {
  const PlayGroundedContextPackObservation({
    required this.packsBuilt,
    required this.entriesBuilt,
    required this.scalarsTotal,
    required this.truncatedEntries,
    required this.truncatedByBudget,
    required this.duplicatesCollapsed,
    required this.continuityRejected,
    required this.materialSanitizations,
    required this.sourcesIncluded,
    required this.sourcesExcludedByBudget,
    required this.integrityBlocked,
    required this.prerequisitesBlocked,
    required this.fallbacks,
    this.durationMs,
  });

  final int packsBuilt;
  final int entriesBuilt;
  final int scalarsTotal;
  final int truncatedEntries;
  final int truncatedByBudget;
  final int duplicatesCollapsed;
  final int continuityRejected;
  final int materialSanitizations;
  final int sourcesIncluded;
  final int sourcesExcludedByBudget;
  final int integrityBlocked;
  final int prerequisitesBlocked;
  final int fallbacks;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'packsBuilt': packsBuilt,
    'entriesBuilt': entriesBuilt,
    'scalarsTotal': scalarsTotal,
    'truncatedEntries': truncatedEntries,
    'truncatedByBudget': truncatedByBudget,
    'duplicatesCollapsed': duplicatesCollapsed,
    'continuityRejected': continuityRejected,
    'materialSanitizations': materialSanitizations,
    'sourcesIncluded': sourcesIncluded,
    'sourcesExcludedByBudget': sourcesExcludedByBudget,
    'integrityBlocked': integrityBlocked,
    'prerequisitesBlocked': prerequisitesBlocked,
    'fallbacks': fallbacks,
    if (durationMs != null) 'durationMs': durationMs,
  };
}
