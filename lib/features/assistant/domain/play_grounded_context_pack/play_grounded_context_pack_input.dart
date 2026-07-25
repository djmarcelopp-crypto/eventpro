import '../play_decision_brief/play_decision_brief.dart';
import '../play_evidence_explorer/play_evidence_explorer.dart';
import '../play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../play_follow_up_continuity/play_follow_up_continuity.dart';
import '../play_response_builder/play_response_builder.dart';
import '../play_turn_integrity/play_turn_integrity.dart';

/// FEATURE-021 — typed input (no rawText / no 017 / no tool payloads).
class PlayGroundedContextPackInput {
  factory PlayGroundedContextPackInput({
    required String playMessageId,
    required String correlationId,
    String? userMessageId,
    PlayResponseCompositionResult? compositionResult,
    PlayEvidenceExplorerResult? evidenceResult,
    PlayEvidenceLinkCoverageResult? linkCoverageResult,
    PlayDecisionBriefResult? decisionBriefResult,
    PlayFollowUpContinuationResult? continuationResult,
    PlayTurnIntegrityResult? turnIntegrityResult,
  }) {
    if (playMessageId.trim().isEmpty) {
      throw ArgumentError.value(playMessageId, 'playMessageId', 'non-empty');
    }
    if (correlationId.trim().isEmpty) {
      throw ArgumentError.value(correlationId, 'correlationId', 'non-empty');
    }
    return PlayGroundedContextPackInput._(
      playMessageId: playMessageId,
      correlationId: correlationId,
      userMessageId: userMessageId,
      compositionResult: compositionResult,
      evidenceResult: evidenceResult,
      linkCoverageResult: linkCoverageResult,
      decisionBriefResult: decisionBriefResult,
      continuationResult: continuationResult,
      turnIntegrityResult: turnIntegrityResult,
    );
  }

  const PlayGroundedContextPackInput._({
    required this.playMessageId,
    required this.correlationId,
    this.userMessageId,
    this.compositionResult,
    this.evidenceResult,
    this.linkCoverageResult,
    this.decisionBriefResult,
    this.continuationResult,
    this.turnIntegrityResult,
  });

  final String playMessageId;
  final String correlationId;
  final String? userMessageId;
  final PlayResponseCompositionResult? compositionResult;
  final PlayEvidenceExplorerResult? evidenceResult;
  final PlayEvidenceLinkCoverageResult? linkCoverageResult;
  final PlayDecisionBriefResult? decisionBriefResult;
  final PlayFollowUpContinuationResult? continuationResult;
  final PlayTurnIntegrityResult? turnIntegrityResult;

  Map<String, Object?> toDeterministicMap() => {
    'playMessageId': playMessageId,
    'hasCorrelationId': true,
    'hasUserMessageId': userMessageId != null,
    'hasCompositionResult': compositionResult != null,
    'hasEvidenceResult': evidenceResult != null,
    'hasLinkCoverageResult': linkCoverageResult != null,
    'hasDecisionBriefResult': decisionBriefResult != null,
    'hasContinuationResult': continuationResult != null,
    'hasTurnIntegrityResult': turnIntegrityResult != null,
  };
}
