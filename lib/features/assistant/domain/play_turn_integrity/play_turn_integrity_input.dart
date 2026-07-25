import '../play_decision_brief/play_decision_brief.dart';
import '../play_evidence_explorer/play_evidence_explorer.dart';
import '../play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../play_follow_up_continuity/play_follow_up_continuity.dart';
import '../play_guided_follow_ups/play_guided_follow_ups.dart';

/// FEATURE-020 — typed input (structural results only; no raw text).
class PlayTurnIntegrityInput {
  factory PlayTurnIntegrityInput({
    required String playMessageId,
    required String correlationId,
    String? userMessageId,
    PlayEvidenceExplorerResult? evidenceResult,
    PlayEvidenceLinkCoverageResult? linkCoverageResult,
    PlayDecisionBriefResult? decisionBriefResult,
    PlayGuidedFollowUpsResult? guidedFollowUpsResult,
    PlayFollowUpContinuationResult? continuationResult,
  }) {
    if (playMessageId.trim().isEmpty) {
      throw ArgumentError.value(playMessageId, 'playMessageId', 'non-empty');
    }
    if (correlationId.trim().isEmpty) {
      throw ArgumentError.value(correlationId, 'correlationId', 'non-empty');
    }
    return PlayTurnIntegrityInput._(
      playMessageId: playMessageId,
      correlationId: correlationId,
      userMessageId: userMessageId,
      evidenceResult: evidenceResult,
      linkCoverageResult: linkCoverageResult,
      decisionBriefResult: decisionBriefResult,
      guidedFollowUpsResult: guidedFollowUpsResult,
      continuationResult: continuationResult,
    );
  }

  const PlayTurnIntegrityInput._({
    required this.playMessageId,
    required this.correlationId,
    this.userMessageId,
    this.evidenceResult,
    this.linkCoverageResult,
    this.decisionBriefResult,
    this.guidedFollowUpsResult,
    this.continuationResult,
  });

  final String playMessageId;
  final String correlationId;
  final String? userMessageId;
  final PlayEvidenceExplorerResult? evidenceResult;
  final PlayEvidenceLinkCoverageResult? linkCoverageResult;
  final PlayDecisionBriefResult? decisionBriefResult;
  final PlayGuidedFollowUpsResult? guidedFollowUpsResult;
  final PlayFollowUpContinuationResult? continuationResult;

  bool get hasAnyArtifact =>
      evidenceResult != null ||
      linkCoverageResult != null ||
      decisionBriefResult != null ||
      guidedFollowUpsResult != null ||
      continuationResult != null;

  Map<String, Object?> toDeterministicMap() => {
    'playMessageId': playMessageId,
    'hasUserMessageId': userMessageId != null,
    'hasCorrelationId': true,
    'hasEvidenceResult': evidenceResult != null,
    'hasLinkCoverageResult': linkCoverageResult != null,
    'hasDecisionBriefResult': decisionBriefResult != null,
    'hasGuidedFollowUpsResult': guidedFollowUpsResult != null,
    'hasContinuationResult': continuationResult != null,
  };
}
