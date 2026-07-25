import '../play_ai_disclosure_consent/play_ai_consent_receipt.dart';
import '../play_ai_disclosure_consent/play_ai_consent_types.dart';
import 'play_consented_request_consent_projection.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — sole adapter allowed to import FEATURE-022 consent models.
class PlayConsentedRequestConsentProjectionAdapter {
  const PlayConsentedRequestConsentProjectionAdapter();

  PlayConsentedRequestConsentProjection? project({
    required PlayAiConsentReceipt? receipt,
    required PlayAiConsentDestinationKind? destinationKind,
    String? correlationId,
  }) {
    if (receipt == null || destinationKind == null) return null;
    return PlayConsentedRequestConsentProjection(
      receiptId: receipt.id,
      messageId: receipt.messageId,
      packId: receipt.packId,
      disclosureId: receipt.disclosureId,
      destinationId: receipt.destinationId,
      correlationId: correlationId ?? receipt.correlationId,
      decision: _mapDecision(receipt.decision),
      remainingUses: receipt.remainingUses,
      consentGeneration: receipt.consentGeneration,
      policyVersion: receipt.policyVersion,
      budgetVersion: receipt.budgetVersion,
      destinationKind: _mapKind(destinationKind),
    );
  }

  static PlayConsentedRequestDecision _mapDecision(PlayAiConsentDecision d) =>
      switch (d) {
        PlayAiConsentDecision.denied => PlayConsentedRequestDecision.denied,
        PlayAiConsentDecision.grantedOnce =>
          PlayConsentedRequestDecision.grantedOnce,
        PlayAiConsentDecision.revoked => PlayConsentedRequestDecision.revoked,
        PlayAiConsentDecision.invalidated =>
          PlayConsentedRequestDecision.invalidated,
        PlayAiConsentDecision.consumed => PlayConsentedRequestDecision.consumed,
      };

  static PlayConsentedRequestDestinationKind _mapKind(
    PlayAiConsentDestinationKind k,
  ) => switch (k) {
    PlayAiConsentDestinationKind.localMock =>
      PlayConsentedRequestDestinationKind.localMock,
    PlayAiConsentDestinationKind.onDevice =>
      PlayConsentedRequestDestinationKind.onDevice,
    PlayAiConsentDestinationKind.remoteProvider =>
      PlayConsentedRequestDestinationKind.remoteProvider,
  };
}
