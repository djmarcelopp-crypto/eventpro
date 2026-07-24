/// FEATURE-013 — supported relationship kinds (never invents beyond evidence).
enum InsightRelationship {
  operationalInconsistency('Inconsistência operacional'),
  executionConflict('Conflito de execução'),
  commercialOpportunity('Oportunidade comercial'),
  readinessGap('Lacuna de prontidão'),
  none('Nenhuma');

  const InsightRelationship(this.labelPt);

  final String labelPt;
}
