/// FEATURE-012 — entry priority for deterministic ordering.
enum TimelinePriority {
  critical('CRITICAL'),
  high('HIGH'),
  medium('MEDIUM'),
  low('LOW'),
  info('INFO');

  const TimelinePriority(this.labelPt);

  final String labelPt;

  /// Lower rank sorts first (critical before info).
  int get sortRank => index;
}
