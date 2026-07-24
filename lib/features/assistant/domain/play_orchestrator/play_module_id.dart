/// FEATURE-010 — stable module ids for PLAY session planning.
enum PlayModuleId {
  lifecycle('Lifecycle'),
  preparation('Preparation'),
  daily('Daily Operations'),
  brain('Event Brain'),
  proposal('Proposal'),
  commercial('Commercial'),
  operational('Operational'),
  multimodal('Multimodal'),
  executiveTimeline('Executive Timeline'),
  crossModuleInsights('Cross Module Insights');

  const PlayModuleId(this.labelPt);

  final String labelPt;

  String get id => name;
}
