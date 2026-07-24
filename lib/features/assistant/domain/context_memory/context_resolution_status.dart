/// FEATURE-011 — outcome of resolving a contextual reference.
enum ContextResolutionStatus {
  none('None'),
  resolved('Resolved'),
  ambiguous('Ambiguous'),
  insufficient('Insufficient');

  const ContextResolutionStatus(this.labelPt);

  final String labelPt;
}
