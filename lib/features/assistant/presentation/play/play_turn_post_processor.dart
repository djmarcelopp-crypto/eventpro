import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_decision_brief/play_decision_brief.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_response_builder/play_response_builder.dart';
import '../../domain/play_turn_integrity/play_turn_integrity.dart';
import '../../domain/tools/assistant_tool.dart';

/// CP-P6 — the ordered post-processing chain of a turn.
///
/// This is the chain that used to live inline in `PlayLocalPipeline.process`,
/// moved here verbatim. Its whole point is that the **order is the contract**:
/// FEATURE-015 runs first and each later step consumes what the earlier ones
/// produced, so the facades cannot be reordered or dropped without changing the
/// grounded pack the turn discloses.
///
/// The order below is exactly the order the inline code used — note that 019
/// sits between 015 and 016, not at the end:
///
/// ```
/// 015 evidenceExplorer      (the facts the turn is allowed to cite)
/// 019 evidenceLinkCoverage  (navigable references; empty for readQuote)
/// 016 decisionBrief         (consumes 015 only, never 019)
/// 017 guidedFollowUps       (consumes 015 + 016)
/// 018 followUpContinuation  (conversational continuity)
/// 020 turnIntegrity         (structural check of 015/019/016/017/018)
/// 021 groundedContextPack   (the pack offered to the model)
/// 022 prepareDisclosure     (projection of 021; authorizes nothing)
/// ```
///
/// Each facade is still called **exactly once per turn**, in that order — the
/// comments in the original code insisted on it and this class is what makes it
/// checkable in one place. The facades keep their own state and observers: the
/// extractions of CP-P4/P5/P6 never change how many times anything is recorded.
///
/// `projection` (the 022 projection intermediate) is deliberately not exposed:
/// it is consumed by `prepareDisclosure` inside the chain and nothing downstream
/// reads it.
///
/// The facades are held with a `…Facade` suffix so the local results in [process]
/// can keep their original names without shadowing them.
class PlayTurnPostProcessor {
  const PlayTurnPostProcessor({
    required this.evidenceExplorerFacade,
    required this.evidenceLinkCoverageFacade,
    required this.decisionBriefFacade,
    required this.guidedFollowUpsFacade,
    required this.followUpContinuityFacade,
    required this.turnIntegrityFacade,
    required this.groundedContextPackFacade,
    required this.aiConsentFacade,
  });

  final LocalPlayEvidenceExplorerFacade evidenceExplorerFacade;
  final LocalPlayEvidenceLinkCoverageFacade evidenceLinkCoverageFacade;
  final LocalPlayDecisionBriefFacade decisionBriefFacade;
  final LocalPlayGuidedFollowUpsFacade guidedFollowUpsFacade;
  final LocalPlayFollowUpContinuityFacade followUpContinuityFacade;
  final LocalPlayTurnIntegrityFacade turnIntegrityFacade;
  final LocalPlayGroundedContextPackFacade groundedContextPackFacade;
  final LocalPlayAiConsentFacade aiConsentFacade;

  PlayTurnPostProcessingResult process(PlayTurnPostProcessingInput input) {
    final evidenceMessageId = input.evidenceMessageId;

    // FEATURE-015 — always exactly once per turn (facade decides engine).
    final evidenceExplorer = evidenceExplorerFacade.explore(
      PlayEvidenceExplorerInput(
        messageId: evidenceMessageId,
        blueprint: input.blueprint,
        correlationId: input.correlationId,
      ),
    );

    // FEATURE-019 — always exactly once after 015 and before 016.
    // readQuote: empty references (public ORC number is never a navigable entityId).
    final evidenceLinkCoverage = evidenceLinkCoverageFacade.compose(
      PlayEvidenceLinkCoverageInput(
        messageId: evidenceMessageId,
        correlationId: input.correlationId,
        references: input.isReadQuote ? const [] : input.toolReferences,
        evidenceResult: evidenceExplorer,
      ),
    );

    // FEATURE-016 — always exactly once per turn (facade decides engine).
    // Input remains evidenceExplorer only — never receives FEATURE-019 coverage.
    final decisionBrief = decisionBriefFacade.compose(
      PlayDecisionBriefInput(
        messageId: evidenceMessageId,
        blueprint: input.blueprint,
        evidenceResult: evidenceExplorer,
        correlationId: input.correlationId,
      ),
    );

    // FEATURE-017 — always exactly once per turn (facade decides engine).
    final guidedFollowUps = guidedFollowUpsFacade.compose(
      PlayGuidedFollowUpsInput(
        messageId: evidenceMessageId,
        blueprint: input.blueprint,
        evidenceResult: evidenceExplorer,
        decisionBriefResult: decisionBrief,
        correlationId: input.correlationId,
      ),
    );

    // FEATURE-018 — always exactly once per normal turn that reaches this stage.
    final followUpContinuation = followUpContinuityFacade.compose(
      PlayFollowUpContinuationInput(
        followUpAnchor: input.followUpAnchor,
        originState: input.originState,
        userMessageId: input.userMessageId,
        playMessageId: evidenceMessageId,
        correlationId: input.correlationId,
      ),
    );

    // FEATURE-020 — always exactly once after 018 (structural integrity only).
    final turnIntegrity = turnIntegrityFacade.compose(
      PlayTurnIntegrityInput(
        playMessageId: evidenceMessageId,
        userMessageId: input.userMessageId,
        correlationId: input.correlationId,
        evidenceResult: evidenceExplorer,
        linkCoverageResult: evidenceLinkCoverage,
        decisionBriefResult: decisionBrief,
        guidedFollowUpsResult: guidedFollowUps,
        continuationResult: followUpContinuation,
      ),
    );

    // FEATURE-021 — always exactly once after 020 (grounded pack; no transmission).
    final groundedContextPack = groundedContextPackFacade.compose(
      PlayGroundedContextPackInput(
        playMessageId: evidenceMessageId,
        userMessageId: input.userMessageId,
        correlationId: input.correlationId,
        compositionResult: input.compositionResult,
        evidenceResult: evidenceExplorer,
        linkCoverageResult: evidenceLinkCoverage,
        decisionBriefResult: decisionBrief,
        continuationResult: followUpContinuation,
        turnIntegrityResult: turnIntegrity,
      ),
    );

    // FEATURE-022 — prepareDisclosure exactly once after 021 (no transmission).
    final projection = const PlayAiConsentPackProjectionAdapter().project(
      groundedContextPack,
      playMessageId: evidenceMessageId,
      correlationId: input.correlationId,
    );
    // Disclosure does not authorize; generation stays on controller decisions.
    final aiConsent = aiConsentFacade.prepareDisclosure(
      PlayAiConsentPrepareInput(
        playMessageId: evidenceMessageId,
        correlationId: input.correlationId,
        projection: projection,
        destination: input.destination,
      ),
    );

    return PlayTurnPostProcessingResult(
      evidenceExplorer: evidenceExplorer,
      evidenceLinkCoverage: evidenceLinkCoverage,
      decisionBrief: decisionBrief,
      guidedFollowUps: guidedFollowUps,
      followUpContinuation: followUpContinuation,
      turnIntegrity: turnIntegrity,
      groundedContextPack: groundedContextPack,
      aiConsent: aiConsent,
    );
  }
}

/// Everything the post-processing chain needs from the turn.
class PlayTurnPostProcessingInput {
  const PlayTurnPostProcessingInput({
    required this.evidenceMessageId,
    required this.blueprint,
    required this.correlationId,
    required this.isReadQuote,
    required this.toolReferences,
    required this.followUpAnchor,
    required this.originState,
    required this.userMessageId,
    required this.compositionResult,
    required this.destination,
  });

  final String evidenceMessageId;
  final PlayResponseBlueprint? blueprint;
  final String correlationId;
  final bool isReadQuote;
  final List<AssistantToolReference> toolReferences;
  final PlayFollowUpAnchor? followUpAnchor;
  final PlayFollowUpOriginState? originState;
  final String? userMessageId;
  final PlayResponseCompositionResult compositionResult;
  final PlayAiConsentDestination? destination;
}

/// What the post-processing chain produced, one entry per feature.
class PlayTurnPostProcessingResult {
  const PlayTurnPostProcessingResult({
    required this.evidenceExplorer,
    required this.evidenceLinkCoverage,
    required this.decisionBrief,
    required this.guidedFollowUps,
    required this.followUpContinuation,
    required this.turnIntegrity,
    required this.groundedContextPack,
    required this.aiConsent,
  });

  final PlayEvidenceExplorerResult evidenceExplorer;
  final PlayEvidenceLinkCoverageResult evidenceLinkCoverage;
  final PlayDecisionBriefResult decisionBrief;
  final PlayGuidedFollowUpsResult guidedFollowUps;
  final PlayFollowUpContinuationResult followUpContinuation;
  final PlayTurnIntegrityResult turnIntegrity;
  final PlayGroundedContextPackResult groundedContextPack;
  final PlayAiConsentResult aiConsent;
}
