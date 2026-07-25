import '../play_ai_disclosure_consent/play_ai_consent_receipt.dart';
import '../play_ai_disclosure_consent/play_ai_consent_types.dart';
import 'play_authorized_local_execution_consent_projection.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — sole adapter allowed to import FEATURE-022 consent models.
class PlayAuthorizedLocalExecutionConsentProjectionAdapter {
  const PlayAuthorizedLocalExecutionConsentProjectionAdapter();

  PlayAuthorizedLocalExecutionConsentProjection? project({
    required PlayAiConsentReceipt? receipt,
    required PlayAiConsentDestinationKind? destinationKind,
    String? correlationId,
  }) {
    if (receipt == null || destinationKind == null) return null;
    return PlayAuthorizedLocalExecutionConsentProjection(
      receiptId: receipt.id,
      messageId: receipt.messageId,
      packId: receipt.packId,
      disclosureId: receipt.disclosureId,
      destinationId: receipt.destinationId,
      correlationId: correlationId ?? receipt.correlationId,
      decisionName: receipt.decision.name,
      remainingUses: receipt.remainingUses,
      consentGeneration: receipt.consentGeneration,
      policyVersion: receipt.policyVersion,
      budgetVersion: receipt.budgetVersion,
      destinationKind: _mapKind(destinationKind),
    );
  }

  static PlayAuthorizedLocalDestinationKind _mapKind(
    PlayAiConsentDestinationKind k,
  ) => switch (k) {
    PlayAiConsentDestinationKind.localMock =>
      PlayAuthorizedLocalDestinationKind.localMock,
    PlayAiConsentDestinationKind.onDevice =>
      PlayAuthorizedLocalDestinationKind.onDevice,
    PlayAiConsentDestinationKind.remoteProvider =>
      PlayAuthorizedLocalDestinationKind.remoteProvider,
  };
}
