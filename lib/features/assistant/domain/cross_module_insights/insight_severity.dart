/// FEATURE-013 — severity (deterministic rank).
enum InsightSeverity {
  critical('CRITICAL'),
  high('HIGH'),
  medium('MEDIUM'),
  low('LOW');

  const InsightSeverity(this.labelPt);

  final String labelPt;

  /// Lower = more severe (critical first).
  int get sortRank => index;
}
