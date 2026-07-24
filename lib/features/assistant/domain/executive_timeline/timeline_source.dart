/// FEATURE-012 — origin module of a timeline entry (read-only reference).
enum TimelineSource {
  lifecycle('Lifecycle'),
  preparation('Preparation'),
  daily('Daily'),
  brain('Event Brain'),
  agenda('Agenda');

  const TimelineSource(this.labelPt);

  final String labelPt;

  /// Stable sort key (lower = earlier in tie-break).
  int get sortRank => index;
}
