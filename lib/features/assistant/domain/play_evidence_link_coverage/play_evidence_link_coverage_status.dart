/// FEATURE-019 — facade outcome status.
enum PlayEvidenceLinkCoverageStatus {
  capabilityDisabled,
  noReferences,
  available,
  partial,
  prerequisitesUnavailable,
  internalFallback;

  String get labelPt => switch (this) {
    PlayEvidenceLinkCoverageStatus.capabilityDisabled =>
      'Capability desabilitada',
    PlayEvidenceLinkCoverageStatus.noReferences => 'Sem referências',
    PlayEvidenceLinkCoverageStatus.available => 'Disponível',
    PlayEvidenceLinkCoverageStatus.partial => 'Parcial',
    PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable =>
      'Pré-requisitos indisponíveis',
    PlayEvidenceLinkCoverageStatus.internalFallback => 'Fallback interno',
  };
}
