/// FEATURE-020 — facade outcome status.
enum PlayTurnIntegrityStatus {
  capabilityDisabled,
  noArtifacts,
  consistent,
  consistentWithLimitations,
  inconsistent,
  internalFallback;

  String get labelPt => switch (this) {
    PlayTurnIntegrityStatus.capabilityDisabled => 'Capability desabilitada',
    PlayTurnIntegrityStatus.noArtifacts => 'Sem artefatos',
    PlayTurnIntegrityStatus.consistent => 'Consistente',
    PlayTurnIntegrityStatus.consistentWithLimitations =>
      'Consistente com limitações',
    PlayTurnIntegrityStatus.inconsistent => 'Inconsistente',
    PlayTurnIntegrityStatus.internalFallback => 'Fallback interno',
  };

  String get indicatorLabelPt => switch (this) {
    PlayTurnIntegrityStatus.consistent => 'Rastreabilidade consistente',
    PlayTurnIntegrityStatus.consistentWithLimitations =>
      'Rastreabilidade parcial',
    PlayTurnIntegrityStatus.inconsistent => 'Verificação estrutural necessária',
    PlayTurnIntegrityStatus.internalFallback =>
      'Validação estrutural indisponível',
    PlayTurnIntegrityStatus.capabilityDisabled ||
    PlayTurnIntegrityStatus.noArtifacts => '',
  };

  static const semanticLimitTooltipPt =
      'Validação estrutural; não confirma a veracidade dos dados.';
}
