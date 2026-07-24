/// FEATURE-012 — display status for an entry (never mutates source).
enum TimelineEntryStatus {
  open('OPEN'),
  attention('ATTENTION'),
  done('DONE'),
  info('INFO');

  const TimelineEntryStatus(this.labelPt);

  final String labelPt;
}
