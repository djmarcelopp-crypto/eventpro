import '../play_evidence_explorer/play_evidence_explorer_result.dart';
import '../play_evidence_explorer/play_evidence_explorer_status.dart';
import '../play_response_builder/play_response_blueprint.dart';

/// FEATURE-016 — typed input (never consumes planner module ids).
class PlayDecisionBriefInput {
  const PlayDecisionBriefInput({
    required this.messageId,
    this.correlationId,
    this.blueprint,
    this.evidenceResult,
  });

  final String messageId;
  final String? correlationId;
  final PlayResponseBlueprint? blueprint;
  final PlayEvidenceExplorerResult? evidenceResult;

  bool get hasUsableBlueprint =>
      blueprint != null && !blueprint!.empty;

  /// Same-turn synchronous pipeline: typed 015 status with matching messageId.
  ///
  /// `available` / `partial` require a non-null bundle with aligned messageId.
  /// Only `noEvidence` may be usable without a bundle.
  bool get hasUsableEvidencePrerequisite {
    final r = evidenceResult;
    if (r == null) return false;
    switch (r.status) {
      case PlayEvidenceExplorerStatus.capabilityDisabled:
      case PlayEvidenceExplorerStatus.internalFallback:
        return false;
      case PlayEvidenceExplorerStatus.available:
      case PlayEvidenceExplorerStatus.partial:
        final bundle = r.bundle;
        if (bundle == null) return false;
        return bundle.messageId == messageId;
      case PlayEvidenceExplorerStatus.noEvidence:
        final bundle = r.bundle;
        if (bundle != null && bundle.messageId != messageId) return false;
        return true;
    }
  }

  bool get hasUsablePrerequisites =>
      hasUsableBlueprint && hasUsableEvidencePrerequisite;

  Map<String, Object?> toDeterministicMap() => {
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'hasBlueprint': blueprint != null,
    'blueprintEmpty': blueprint?.empty,
    'evidenceStatus': evidenceResult?.status.labelPt,
    'hasEvidenceBundle': evidenceResult?.bundle != null,
  };
}
