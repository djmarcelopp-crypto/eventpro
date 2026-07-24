/// FEATURE-018 — facade status for Follow-up Continuity.
enum PlayFollowUpContinuationStatus {
  capabilityDisabled,
  noPendingAnchor,
  attached,
  staleAnchor,
  mismatchedAnchor,
  internalFallback;

  String get labelPt => switch (this) {
    capabilityDisabled => 'CAPABILITY_DISABLED',
    noPendingAnchor => 'NO_PENDING_ANCHOR',
    attached => 'ATTACHED',
    staleAnchor => 'STALE_ANCHOR',
    mismatchedAnchor => 'MISMATCHED_ANCHOR',
    internalFallback => 'INTERNAL_FALLBACK',
  };
}
