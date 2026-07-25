/// FEATURE-021 — facade outcome status.
enum PlayGroundedContextPackStatus {
  capabilityDisabled,
  prerequisitesUnavailable,
  integrityBlocked,
  noContext,
  ready,
  readyWithLimitations,
  internalFallback;

  String get labelPt => switch (this) {
    PlayGroundedContextPackStatus.capabilityDisabled =>
      'Capability desabilitada',
    PlayGroundedContextPackStatus.prerequisitesUnavailable =>
      'Pré-requisitos indisponíveis',
    PlayGroundedContextPackStatus.integrityBlocked => 'Integridade bloqueada',
    PlayGroundedContextPackStatus.noContext => 'Sem contexto',
    PlayGroundedContextPackStatus.ready => 'Pronto',
    PlayGroundedContextPackStatus.readyWithLimitations =>
      'Pronto com limitações',
    PlayGroundedContextPackStatus.internalFallback => 'Fallback interno',
  };
}
