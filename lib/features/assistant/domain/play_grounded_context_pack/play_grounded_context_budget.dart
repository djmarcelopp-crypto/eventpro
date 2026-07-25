import 'play_grounded_context_types.dart';

/// FEATURE-021 — closed budget constants (immutable).
class PlayGroundedContextBudget {
  const PlayGroundedContextBudget._();

  static const int budgetVersion = 1;
  static const int maxEntries = 32;
  static const int maxLimitation = 6;
  static const int maxContinuity = 1;
  static const int maxResponseFact = 12;
  static const int maxEvidenceAndCorrelation = 12;
  static const int maxDecision = 6;
  static const int maxScalarsPerEntry = 600;
  static const int maxTotalScalars = 12000;
  static const int maxSources = 16;

  static int quotaFor(PlayGroundedContextEntryKind kind) => switch (kind) {
    PlayGroundedContextEntryKind.limitation => maxLimitation,
    PlayGroundedContextEntryKind.continuity => maxContinuity,
    PlayGroundedContextEntryKind.responseFact => maxResponseFact,
    PlayGroundedContextEntryKind.evidenceFact ||
    PlayGroundedContextEntryKind.correlation => maxEvidenceAndCorrelation,
    PlayGroundedContextEntryKind.decision => maxDecision,
  };

  /// Evidence+correlation share one pool — track jointly in engine.
  static bool sharesEvidencePool(PlayGroundedContextEntryKind kind) =>
      kind == PlayGroundedContextEntryKind.evidenceFact ||
      kind == PlayGroundedContextEntryKind.correlation;
}
