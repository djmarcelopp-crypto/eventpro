/// FEATURE-015 — typed facade status.
enum PlayEvidenceExplorerStatus {
  available,
  capabilityDisabled,
  noEvidence,
  partial,
  internalFallback;

  String get labelPt => switch (this) {
    available => 'AVAILABLE',
    capabilityDisabled => 'CAPABILITY_DISABLED',
    noEvidence => 'NO_EVIDENCE',
    partial => 'PARTIAL',
    internalFallback => 'INTERNAL_FALLBACK',
  };
}
