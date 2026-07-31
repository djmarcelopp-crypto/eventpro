// FEATURE-025 — closed enums (status, severity, check codes).

enum PlayModelOutputIntegrityStatus {
  capabilityDisabled,
  notApplicable,
  prerequisitesUnavailable,
  verified,
  verifiedWithCaution,
  rejected,
  internalFallback;

  String get labelPt => switch (this) {
    PlayModelOutputIntegrityStatus.capabilityDisabled =>
      'Capability desabilitada',
    PlayModelOutputIntegrityStatus.notApplicable => 'Não aplicável',
    PlayModelOutputIntegrityStatus.prerequisitesUnavailable =>
      'Pré-requisitos indisponíveis',
    PlayModelOutputIntegrityStatus.verified => 'Verificado',
    PlayModelOutputIntegrityStatus.verifiedWithCaution =>
      'Verificado com ressalva',
    PlayModelOutputIntegrityStatus.rejected => 'Rejeitado',
    PlayModelOutputIntegrityStatus.internalFallback => 'Fallback interno',
  };

  /// Statuses that require a non-null review payload.
  bool get requiresReview => switch (this) {
    PlayModelOutputIntegrityStatus.verified ||
    PlayModelOutputIntegrityStatus.verifiedWithCaution ||
    PlayModelOutputIntegrityStatus.rejected ||
    PlayModelOutputIntegrityStatus.notApplicable => true,
    PlayModelOutputIntegrityStatus.capabilityDisabled ||
    PlayModelOutputIntegrityStatus.prerequisitesUnavailable ||
    PlayModelOutputIntegrityStatus.internalFallback => false,
  };
}

enum PlayModelOutputIntegritySeverity { error, warning }

/// FEATURE-025 v1 check catalog.
enum PlayModelOutputIntegrityCheckCode {
  planIdMismatch,
  recordIdMismatch,
  outputIdMismatch,
  requestDigestMismatch,
  contentDigestMismatch,
  scalarCountMismatch,
  consumedReceiptKeyMismatch,
  providerInvokedMismatch,
  consentConsumedMismatch,
  timeoutMismatch,
  outcomeKindMismatch,
  policyVersionMismatch,
  budgetScalarsMismatch,
  unexpectedOutput,
  unexpectedRecord,
  missingOutput,
  missingRecord,
  sanitizedMismatch,
  forbiddenControls,
  recomputedOutputIdMismatch,
  outputTruncated;

  PlayModelOutputIntegritySeverity get derivedSeverity =>
      this == PlayModelOutputIntegrityCheckCode.outputTruncated
      ? PlayModelOutputIntegritySeverity.warning
      : PlayModelOutputIntegritySeverity.error;

  bool get blocksPresentation =>
      derivedSeverity == PlayModelOutputIntegritySeverity.error;
}
