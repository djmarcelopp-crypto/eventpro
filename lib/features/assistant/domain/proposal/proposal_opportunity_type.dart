/// FEATURE-004 — commercial opportunity kinds for proposal copilot (suggest only).
enum ProposalOpportunityType {
  ledPanel,
  scenicLighting,
  coverage,
  streaming,
  generator,
  backdrop,
  additionalSound,
}

extension ProposalOpportunityTypeLabel on ProposalOpportunityType {
  String get labelPt => switch (this) {
    ProposalOpportunityType.ledPanel => 'LED_PANEL',
    ProposalOpportunityType.scenicLighting => 'SCENIC_LIGHTING',
    ProposalOpportunityType.coverage => 'COVERAGE',
    ProposalOpportunityType.streaming => 'STREAMING',
    ProposalOpportunityType.generator => 'GENERATOR',
    ProposalOpportunityType.backdrop => 'BACKDROP',
    ProposalOpportunityType.additionalSound => 'ADDITIONAL_SOUND',
  };

  String get titlePt => switch (this) {
    ProposalOpportunityType.ledPanel => 'Painel de LED',
    ProposalOpportunityType.scenicLighting => 'Iluminação cênica',
    ProposalOpportunityType.coverage => 'Cobertura',
    ProposalOpportunityType.streaming => 'Streaming',
    ProposalOpportunityType.generator => 'Gerador',
    ProposalOpportunityType.backdrop => 'Backdrop',
    ProposalOpportunityType.additionalSound => 'Som adicional',
  };
}
