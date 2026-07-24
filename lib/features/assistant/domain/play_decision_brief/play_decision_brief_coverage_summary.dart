import 'play_decision_brief_coverage.dart';

/// FEATURE-016 — typed coverage summary (not a semantic brief item).
///
/// Never invents factual text. Never counted in [PlayDecisionBrief.itemCount].
class PlayDecisionBriefCoverageSummary {
  const PlayDecisionBriefCoverageSummary({
    required this.evidenceItemCount,
    required this.availableCount,
    required this.unavailableCount,
    required this.unclassifiedCount,
    required this.linkIntentCount,
    required this.duplicateEvidenceCollapsed,
    required this.overall,
  });

  final int evidenceItemCount;
  final int availableCount;
  final int unavailableCount;
  final int unclassifiedCount;
  final int linkIntentCount;
  final int duplicateEvidenceCollapsed;
  final PlayDecisionBriefCoverage overall;

  bool get isEmpty =>
      evidenceItemCount == 0 &&
      availableCount == 0 &&
      unavailableCount == 0 &&
      unclassifiedCount == 0 &&
      linkIntentCount == 0;

  Map<String, Object?> toDeterministicMap() => {
    'evidenceItemCount': evidenceItemCount,
    'availableCount': availableCount,
    'unavailableCount': unavailableCount,
    'unclassifiedCount': unclassifiedCount,
    'linkIntentCount': linkIntentCount,
    'duplicateEvidenceCollapsed': duplicateEvidenceCollapsed,
    'overall': overall.name,
    'isSemanticItem': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayDecisionBriefCoverageSummary &&
          other.evidenceItemCount == evidenceItemCount &&
          other.availableCount == availableCount &&
          other.unavailableCount == unavailableCount &&
          other.unclassifiedCount == unclassifiedCount &&
          other.linkIntentCount == linkIntentCount &&
          other.duplicateEvidenceCollapsed == duplicateEvidenceCollapsed &&
          other.overall == overall;

  @override
  int get hashCode => Object.hash(
    evidenceItemCount,
    availableCount,
    unavailableCount,
    unclassifiedCount,
    linkIntentCount,
    duplicateEvidenceCollapsed,
    overall,
  );
}
