import '../play_decision_brief/play_decision_brief_result.dart';
import '../play_decision_brief/play_decision_brief_status.dart';
import '../play_evidence_explorer/play_evidence_explorer_result.dart';
import '../play_evidence_explorer/play_evidence_explorer_status.dart';
import '../play_response_builder/play_response_blueprint.dart';

/// FEATURE-017 — typed input (no user free text / planModuleIds).
class PlayGuidedFollowUpsInput {
  const PlayGuidedFollowUpsInput({
    required this.messageId,
    this.correlationId,
    this.blueprint,
    this.evidenceResult,
    this.decisionBriefResult,
  });

  final String messageId;
  final String? correlationId;
  final PlayResponseBlueprint? blueprint;
  final PlayEvidenceExplorerResult? evidenceResult;
  final PlayDecisionBriefResult? decisionBriefResult;

  /// R1: blueprint usable when limitations or items exist.
  bool get hasUsableBlueprint =>
      blueprint != null &&
      (blueprint!.limitations.isNotEmpty || blueprint!.itemCount > 0);

  /// R2: any present bundle/brief with mismatched messageId fails whole composition.
  bool get hasMessageIdConflict {
    final ev = evidenceResult;
    if (ev?.bundle != null && ev!.bundle!.messageId != messageId) {
      return true;
    }
    final db = decisionBriefResult;
    if (db?.brief != null && db!.brief!.messageId != messageId) {
      return true;
    }
    return false;
  }

  /// R2: bilateral correlationId conflict fails whole composition.
  bool get hasCorrelationIdConflict {
    final inputCorr = correlationId;
    if (inputCorr == null) return false;
    final ev = evidenceResult;
    final bundleCorr = ev?.bundle?.correlationId;
    if (bundleCorr != null && bundleCorr != inputCorr) return true;
    final briefCorr = decisionBriefResult?.brief?.correlationId;
    if (briefCorr != null && briefCorr != inputCorr) return true;
    return false;
  }

  bool get hasHardAlignmentConflict =>
      hasMessageIdConflict || hasCorrelationIdConflict;

  bool get hasUsableEvidence {
    final r = evidenceResult;
    if (r == null) return false;
    switch (r.status) {
      case PlayEvidenceExplorerStatus.capabilityDisabled:
      case PlayEvidenceExplorerStatus.internalFallback:
        return false;
      case PlayEvidenceExplorerStatus.available:
      case PlayEvidenceExplorerStatus.partial:
        final b = r.bundle;
        return b != null && b.messageId == messageId;
      case PlayEvidenceExplorerStatus.noEvidence:
        final b = r.bundle;
        if (b != null && b.messageId != messageId) return false;
        return true;
    }
  }

  /// R1/R2: 016 readable only for valid statuses with aligned brief when required.
  bool get hasReadableDecisionBrief {
    final r = decisionBriefResult;
    if (r == null) return false;
    switch (r.status) {
      case PlayDecisionBriefStatus.capabilityDisabled:
      case PlayDecisionBriefStatus.prerequisitesUnavailable:
      case PlayDecisionBriefStatus.internalFallback:
        return false;
      case PlayDecisionBriefStatus.available:
      case PlayDecisionBriefStatus.partial:
        final b = r.brief;
        return b != null && b.messageId == messageId;
      case PlayDecisionBriefStatus.noBrief:
        // R2: noBrief without brief is invalid 016 source.
        final b = r.brief;
        return b != null && b.messageId == messageId;
    }
  }

  bool get hasUsablePrerequisites =>
      !hasHardAlignmentConflict &&
      (hasUsableBlueprint || hasUsableEvidence || hasReadableDecisionBrief);

  Map<String, Object?> toDeterministicMap() => {
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'hasBlueprint': blueprint != null,
    'hasEvidenceResult': evidenceResult != null,
    'hasDecisionBriefResult': decisionBriefResult != null,
    'hasUsableBlueprint': hasUsableBlueprint,
    'hasUsableEvidence': hasUsableEvidence,
    'hasReadableDecisionBrief': hasReadableDecisionBrief,
  };
}
