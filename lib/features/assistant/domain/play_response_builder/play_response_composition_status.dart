/// FEATURE-014 — typed composition outcome (never ambiguous null).
enum PlayResponseCompositionStatus {
  /// Engine ran; blueprint is ready for PLAY presentation.
  composed,

  /// Capability off — engine not executed; use legacy reply path.
  capabilityDisabled,

  /// Engine ran; blueprint includes explicit limitations.
  insufficientContext,

  /// Unexpected failure — use legacy reply; count compositionFallbacks.
  internalFallback,
}

extension PlayResponseCompositionStatusLabel on PlayResponseCompositionStatus {
  String get labelPt => switch (this) {
    PlayResponseCompositionStatus.composed => 'COMPOSED',
    PlayResponseCompositionStatus.capabilityDisabled => 'CAPABILITY_DISABLED',
    PlayResponseCompositionStatus.insufficientContext => 'INSUFFICIENT_CONTEXT',
    PlayResponseCompositionStatus.internalFallback => 'INTERNAL_FALLBACK',
  };
}
