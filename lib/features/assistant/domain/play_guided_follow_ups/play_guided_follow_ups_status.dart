/// FEATURE-017 — facade status for Guided Follow-ups.
enum PlayGuidedFollowUpsStatus {
  available,
  capabilityDisabled,
  prerequisitesUnavailable,
  noFollowUps,
  internalFallback;

  String get labelPt => switch (this) {
    available => 'AVAILABLE',
    capabilityDisabled => 'CAPABILITY_DISABLED',
    prerequisitesUnavailable => 'PREREQUISITES_UNAVAILABLE',
    noFollowUps => 'NO_FOLLOW_UPS',
    internalFallback => 'INTERNAL_FALLBACK',
  };
}
