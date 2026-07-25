// FEATURE-024 — closed enums (status, health, port outcomes, destination).

enum PlayAuthorizedLocalExecutionStatus {
  capabilityDisabled,
  prerequisitesUnavailable,
  consentRequired,
  destinationUnsupported,
  promptBudgetExceeded,
  requestBuildFailed,
  providerUnavailable,
  staleDiscarded,
  providerFailure,
  timedOut,
  completed,
  internalFallback;

  String get labelPt => switch (this) {
    PlayAuthorizedLocalExecutionStatus.capabilityDisabled =>
      'Capability desabilitada',
    PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable =>
      'Pré-requisitos indisponíveis',
    PlayAuthorizedLocalExecutionStatus.consentRequired =>
      'Consentimento necessário',
    PlayAuthorizedLocalExecutionStatus.destinationUnsupported =>
      'Destino não suportado',
    PlayAuthorizedLocalExecutionStatus.promptBudgetExceeded =>
      'Orçamento de prompt excedido',
    PlayAuthorizedLocalExecutionStatus.requestBuildFailed =>
      'Falha na construção do request',
    PlayAuthorizedLocalExecutionStatus.providerUnavailable =>
      'Provider indisponível',
    PlayAuthorizedLocalExecutionStatus.staleDiscarded => 'Descartado (stale)',
    PlayAuthorizedLocalExecutionStatus.providerFailure => 'Falha do provider',
    PlayAuthorizedLocalExecutionStatus.timedOut => 'Timeout',
    PlayAuthorizedLocalExecutionStatus.completed => 'Concluído',
    PlayAuthorizedLocalExecutionStatus.internalFallback => 'Fallback interno',
  };
}

/// Port-level health (domain; not model_provider).
enum PlayAuthorizedLocalProviderHealth { ready, unavailable }

enum PlayAuthorizedLocalPortOutcomeKind {
  promptBudgetExceeded,
  requestBuildFailed,
  authorizationDenied,
  providerFailure,
  timedOut,
  completed,
}

enum PlayAuthorizedLocalDestinationKind { localMock, onDevice, remoteProvider }

enum PlayAuthorizedLocalProjectedEntryKind {
  limitation,
  continuity,
  responseFact,
  evidenceFact,
  correlation,
  decision,
}

enum PlayAuthorizedLocalProjectedSupport {
  supported,
  partiallySupported,
  structuralOnly,
}
