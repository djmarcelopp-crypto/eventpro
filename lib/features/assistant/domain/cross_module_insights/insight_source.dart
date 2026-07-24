/// FEATURE-013 — source module of an evidence/insight.
enum InsightSource {
  lifecycle('Lifecycle'),
  preparation('Preparation'),
  daily('Daily'),
  brain('Event Brain'),
  commercial('Commercial'),
  proposal('Proposal'),
  operational('Operational'),
  executiveTimeline('Executive Timeline'),
  contextMemory('Context Memory');

  const InsightSource(this.labelPt);

  final String labelPt;
}
