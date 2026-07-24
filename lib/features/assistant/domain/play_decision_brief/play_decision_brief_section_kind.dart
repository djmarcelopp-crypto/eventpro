/// FEATURE-016 — Decision Brief section kinds.
enum PlayDecisionBriefSectionKind {
  attention('Atenção'),
  correlations('Correlações'),
  evidenceCoverage('Cobertura de evidências'),
  limitations('Limitações');

  const PlayDecisionBriefSectionKind(this.labelPt);

  final String labelPt;

  int get displayOrder => index;
}
