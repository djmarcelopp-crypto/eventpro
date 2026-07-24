/// FEATURE-017 — closed catalog entry identifiers.
enum PlayGuidedFollowUpKind {
  provideEventContext,
  specifyTimelineScope,
  chooseModulesToCompare,
  clarifyEvidenceSource,
  requestSupportingInformation,
  narrowDecisionScope;

  /// Lower = higher priority (catalog-aligned ranks).
  int get defaultPriorityRank => switch (this) {
    provideEventContext => 1,
    specifyTimelineScope => 2,
    chooseModulesToCompare => 3,
    requestSupportingInformation => 4,
    clarifyEvidenceSource => 5,
    narrowDecisionScope => 7,
  };
}
