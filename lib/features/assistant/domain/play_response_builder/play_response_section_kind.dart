/// FEATURE-014 — section kinds for PLAY response blueprint.
enum PlayResponseSectionKind {
  summary('Resumo'),
  highlights('Destaques'),
  timeline('Linha do tempo'),
  crossModuleInsights('Insights entre módulos'),
  evidence('Evidências'),
  limitations('Limitações de contexto');

  const PlayResponseSectionKind(this.labelPt);

  final String labelPt;

  /// Stable sort order for sections in the blueprint.
  int get displayOrder => index;
}
