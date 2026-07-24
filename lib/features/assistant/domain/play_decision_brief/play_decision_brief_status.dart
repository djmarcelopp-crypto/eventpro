/// FEATURE-016 — facade status for Decision Brief composition.
enum PlayDecisionBriefStatus {
  available,
  capabilityDisabled,
  prerequisitesUnavailable,
  noBrief,
  partial,
  internalFallback;

  String get labelPt => switch (this) {
    available => 'AVAILABLE',
    capabilityDisabled => 'CAPABILITY_DISABLED',
    prerequisitesUnavailable => 'PREREQUISITES_UNAVAILABLE',
    noBrief => 'NO_BRIEF',
    partial => 'PARTIAL',
    internalFallback => 'INTERNAL_FALLBACK',
  };
}
