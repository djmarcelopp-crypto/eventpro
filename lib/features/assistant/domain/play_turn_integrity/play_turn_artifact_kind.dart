/// FEATURE-020 — closed order of upstream PLAY turn artifacts.
enum PlayTurnArtifactKind {
  evidence,
  linkCoverage,
  decisionBrief,
  guidedFollowUps,
  continuation;

  int get sortRank => index;
}
