/// FEATURE-018 — derived UI/controller phase (not an event log).
enum PlayFollowUpAnchorPhase {
  none,
  armed,
  inFlight,
  restoredAfterFailure;

  String get labelPt => switch (this) {
    none => 'NONE',
    armed => 'ARMED',
    inFlight => 'IN_FLIGHT',
    restoredAfterFailure => 'RESTORED_AFTER_FAILURE',
  };
}
