import 'play_ai_consent_observation.dart';
import 'play_ai_consent_receipt.dart';
import 'play_ai_consent_types.dart';
import 'play_ai_disclosure.dart';

/// FEATURE-022 — prepare / decision result (status × payload invariants).
class PlayAiConsentResult {
  factory PlayAiConsentResult({
    required PlayAiConsentStatus status,
    required PlayAiConsentObservation observation,
    PlayAiDisclosure? disclosure,
    PlayAiConsentReceipt? receipt,
    String? errorLabel,
  }) {
    switch (status) {
      case PlayAiConsentStatus.consentConsumed:
        if (receipt == null ||
            receipt.decision != PlayAiConsentDecision.consumed ||
            receipt.remainingUses != 0) {
          throw ArgumentError(
            'consentConsumed requires consumed receipt with remainingUses=0',
          );
        }
      case PlayAiConsentStatus.consentGranted:
        if (receipt == null ||
            receipt.decision != PlayAiConsentDecision.grantedOnce ||
            receipt.remainingUses != 1) {
          throw ArgumentError(
            'consentGranted requires grantedOnce receipt with remainingUses=1',
          );
        }
      default:
        break;
    }
    return PlayAiConsentResult._(
      status: status,
      observation: observation,
      disclosure: disclosure,
      receipt: receipt,
      errorLabel: errorLabel,
    );
  }

  const PlayAiConsentResult._({
    required this.status,
    required this.observation,
    this.disclosure,
    this.receipt,
    this.errorLabel,
  });

  final PlayAiConsentStatus status;
  final PlayAiDisclosure? disclosure;
  final PlayAiConsentReceipt? receipt;
  final PlayAiConsentObservation observation;
  final String? errorLabel;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.name,
    'hasDisclosure': disclosure != null,
    'hasReceipt': receipt != null,
    'disclosure': disclosure?.toDeterministicMap(),
    'receipt': receipt?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'causesTransmission': false,
    'invokesProvider': false,
    'altersReply': false,
  };
}
