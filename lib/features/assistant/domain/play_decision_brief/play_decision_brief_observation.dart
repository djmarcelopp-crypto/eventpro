/// FEATURE-016 — construction metrics (no PII / content).
class PlayDecisionBriefObservation {
  const PlayDecisionBriefObservation({
    required this.decisionBriefsBuilt,
    required this.decisionBriefSectionsBuilt,
    required this.decisionBriefItemsBuilt,
    required this.decisionBriefEvidenceRefsLinked,
    required this.decisionBriefDuplicatesCollapsed,
    required this.decisionBriefPartial,
    required this.decisionBriefFallbacks,
    this.durationMs = 0,
  });

  final int decisionBriefsBuilt;
  final int decisionBriefSectionsBuilt;
  final int decisionBriefItemsBuilt;
  final int decisionBriefEvidenceRefsLinked;
  final int decisionBriefDuplicatesCollapsed;
  final int decisionBriefPartial;
  final int decisionBriefFallbacks;
  final int durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'decisionBriefsBuilt': decisionBriefsBuilt,
    'decisionBriefSectionsBuilt': decisionBriefSectionsBuilt,
    'decisionBriefItemsBuilt': decisionBriefItemsBuilt,
    'decisionBriefEvidenceRefsLinked': decisionBriefEvidenceRefsLinked,
    'decisionBriefDuplicatesCollapsed': decisionBriefDuplicatesCollapsed,
    'decisionBriefPartial': decisionBriefPartial,
    'decisionBriefFallbacks': decisionBriefFallbacks,
    'durationMs': durationMs,
    'logsMessageContent': false,
  };
}
