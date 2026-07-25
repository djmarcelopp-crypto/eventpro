/// FEATURE-020 — issue severity (fixed by issue code).
enum PlayTurnIntegritySeverity {
  error,
  warning;

  int get sortRank => switch (this) {
    PlayTurnIntegritySeverity.error => 0,
    PlayTurnIntegritySeverity.warning => 1,
  };
}
