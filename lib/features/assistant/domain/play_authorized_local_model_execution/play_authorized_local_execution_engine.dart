import 'play_authorized_local_execution_input.dart';
import 'play_authorized_local_execution_payload.dart';
import 'play_authorized_local_execution_plan.dart';
import 'play_authorized_local_execution_policy.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — pure plan/payload builder (no Flutter / no provider).
class LocalPlayAuthorizedLocalExecutionEngine {
  const LocalPlayAuthorizedLocalExecutionEngine();

  PlayAuthorizedLocalEngineBuild build(
    PlayAuthorizedLocalExecutionInput input,
  ) {
    final consent = input.consentProjection;
    final envelope = input.envelopeProjection;
    if (consent == null || envelope == null) {
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable,
      );
    }
    if (consent.messageId != input.playMessageId) {
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable,
      );
    }
    if (!consent.isStructurallyGrantedActive) {
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.consentRequired,
      );
    }
    if (consent.consentGeneration != input.activeConsentGeneration) {
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable,
      );
    }
    if (!PlayAuthorizedLocalExecutionPolicy.supportsDestination(
      consent.destinationKind,
    )) {
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.destinationUnsupported,
      );
    }

    final plan = PlayAuthorizedLocalExecutionPlan(
      messageId: input.playMessageId,
      envelopeId: envelope.envelopeId,
      leaseId: envelope.leaseId,
      receiptId: consent.receiptId,
      consentGeneration: consent.consentGeneration,
      destinationKind: consent.destinationKind,
      entryCount: envelope.entries.length,
      contextScalarCount: envelope.entries.fold<int>(
        0,
        (a, e) => a + e.scalarCount,
      ),
      instructionScalarCount: envelope.trustedInstructionScalarCount,
    );
    final payload = PlayAuthorizedLocalExecutionPayload(
      plan: plan,
      envelope: envelope,
    );
    if (payload.exceedsPromptBudget) {
      return PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.promptBudgetExceeded,
        plan: plan,
        payload: payload,
      );
    }
    // Null failure status = ready to invoke (not a terminal Result status).
    return PlayAuthorizedLocalEngineBuild(plan: plan, payload: payload);
  }
}

/// Intermediate engine build (not a terminal message Result).
class PlayAuthorizedLocalEngineBuild {
  const PlayAuthorizedLocalEngineBuild({this.status, this.plan, this.payload});

  /// Non-null = pre-invoke failure mapped to Result status.
  final PlayAuthorizedLocalExecutionStatus? status;
  final PlayAuthorizedLocalExecutionPlan? plan;
  final PlayAuthorizedLocalExecutionPayload? payload;

  bool get isReadyToExecute => status == null && payload != null;
}
