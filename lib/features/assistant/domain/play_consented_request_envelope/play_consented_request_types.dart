// FEATURE-023 — closed enums (status, purpose, projections, destination).

enum PlayConsentedRequestStatus {
  capabilityDisabled,
  prerequisitesUnavailable,
  consentRequired,
  destinationIneligible,
  alreadyPrepared,
  prepared,
  preparationInvalidated,
  preparationConsumed,
  internalFallback;

  String get labelPt => switch (this) {
    PlayConsentedRequestStatus.capabilityDisabled => 'Capability desabilitada',
    PlayConsentedRequestStatus.prerequisitesUnavailable =>
      'Pré-requisitos indisponíveis',
    PlayConsentedRequestStatus.consentRequired => 'Consentimento necessário',
    PlayConsentedRequestStatus.destinationIneligible => 'Destino inelegível',
    PlayConsentedRequestStatus.alreadyPrepared => 'Já preparada',
    PlayConsentedRequestStatus.prepared => 'Preparada',
    PlayConsentedRequestStatus.preparationInvalidated =>
      'Preparação invalidada',
    PlayConsentedRequestStatus.preparationConsumed => 'Preparação consumida',
    PlayConsentedRequestStatus.internalFallback => 'Fallback interno',
  };
}

enum PlayConsentedRequestPurpose { groundedExplanation }

enum PlayConsentedRequestSegmentKind {
  trustedInstruction,
  untrustedContextEntry,
}

enum PlayConsentedRequestDestinationKind { localMock, onDevice, remoteProvider }

enum PlayConsentedRequestProjectedPackStatus {
  ready,
  readyWithLimitations,
  unavailable;

  bool get isUsable =>
      this == PlayConsentedRequestProjectedPackStatus.ready ||
      this == PlayConsentedRequestProjectedPackStatus.readyWithLimitations;
}

enum PlayConsentedRequestProjectedEntryKind {
  limitation,
  continuity,
  responseFact,
  evidenceFact,
  correlation,
  decision;

  int get sortRank => index;
}

enum PlayConsentedRequestProjectedSupport {
  supported,
  partiallySupported,
  structuralOnly;

  int get conservativeRank => switch (this) {
    PlayConsentedRequestProjectedSupport.supported => 0,
    PlayConsentedRequestProjectedSupport.partiallySupported => 1,
    PlayConsentedRequestProjectedSupport.structuralOnly => 2,
  };
}

enum PlayConsentedRequestDecision {
  denied,
  grantedOnce,
  revoked,
  invalidated,
  consumed,
}
