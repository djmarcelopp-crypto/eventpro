/// FEATURE-025 — cumulative observation counters (facade-owned).
class PlayModelOutputIntegrityObservation {
  const PlayModelOutputIntegrityObservation({
    required this.outputIntegrityReviewsCompleted,
    required this.outputIntegrityVerified,
    required this.outputIntegrityVerifiedWithCaution,
    required this.outputIntegrityRejected,
    required this.outputIntegrityNotApplicable,
    required this.outputIntegrityPrerequisitesUnavailable,
    required this.outputIntegrityCapabilityDisabled,
    required this.outputIntegrityFallbacks,
    required this.outputIntegrityOutputsSuppressed,
    this.durationMs,
  });

  final int outputIntegrityReviewsCompleted;
  final int outputIntegrityVerified;
  final int outputIntegrityVerifiedWithCaution;
  final int outputIntegrityRejected;
  final int outputIntegrityNotApplicable;
  final int outputIntegrityPrerequisitesUnavailable;
  final int outputIntegrityCapabilityDisabled;
  final int outputIntegrityFallbacks;
  final int outputIntegrityOutputsSuppressed;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'outputIntegrityReviewsCompleted': outputIntegrityReviewsCompleted,
    'outputIntegrityVerified': outputIntegrityVerified,
    'outputIntegrityVerifiedWithCaution': outputIntegrityVerifiedWithCaution,
    'outputIntegrityRejected': outputIntegrityRejected,
    'outputIntegrityNotApplicable': outputIntegrityNotApplicable,
    'outputIntegrityPrerequisitesUnavailable':
        outputIntegrityPrerequisitesUnavailable,
    'outputIntegrityCapabilityDisabled': outputIntegrityCapabilityDisabled,
    'outputIntegrityFallbacks': outputIntegrityFallbacks,
    'outputIntegrityOutputsSuppressed': outputIntegrityOutputsSuppressed,
    'hasDurationMs': durationMs != null,
    'causesTransmission': false,
    'rewritesContent': false,
    'persistsOutput': false,
  };
}
