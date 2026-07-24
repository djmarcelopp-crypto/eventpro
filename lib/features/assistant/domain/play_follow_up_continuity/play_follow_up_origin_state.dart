/// FEATURE-018 — origin revalidation computed by the controller (not the facade).
enum PlayFollowUpOriginState {
  available,
  stale,
  mismatched;

  String get labelPt => switch (this) {
    available => 'AVAILABLE',
    stale => 'STALE',
    mismatched => 'MISMATCHED',
  };
}
