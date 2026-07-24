/// FEATURE-010 — plan execution shape.
enum PlayPlanKind {
  single('Single Module'),
  sequential('Sequential'),
  parallel('Parallel'),
  merged('Merged');

  const PlayPlanKind(this.labelPt);

  final String labelPt;
}
