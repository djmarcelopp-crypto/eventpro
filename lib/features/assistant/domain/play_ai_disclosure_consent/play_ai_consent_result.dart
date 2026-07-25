import 'play_ai_consent_observation.dart';
import 'play_ai_consent_receipt.dart';
import 'play_ai_consent_types.dart';
import 'play_ai_disclosure.dart';

/// FEATURE-022 — prepare / decision result.
class PlayAiConsentResult {
  const PlayAiConsentResult({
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
