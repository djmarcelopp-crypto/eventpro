// FEATURE-021 — closed enums (Support, SourceKind, EntryKind).

enum PlayGroundedContextSupport {
  supported,
  partiallySupported,
  structuralOnly;

  /// Higher = more conservative (wins on merge).
  int get conservativeRank => switch (this) {
    PlayGroundedContextSupport.supported => 0,
    PlayGroundedContextSupport.partiallySupported => 1,
    PlayGroundedContextSupport.structuralOnly => 2,
  };

  static PlayGroundedContextSupport moreConservative(
    PlayGroundedContextSupport a,
    PlayGroundedContextSupport b,
  ) => a.conservativeRank >= b.conservativeRank ? a : b;
}

enum PlayGroundedContextSourceKind {
  response,
  evidence,
  decision,
  continuity,
  linkCoverage,
}

enum PlayGroundedContextEntryKind {
  limitation,
  continuity,
  responseFact,
  evidenceFact,
  correlation,
  decision;

  int get sortRank => index;
}

enum PlayGroundedContextAssociationKind {
  none,
  exactEvidenceMatch,
  consultedSource,
}
