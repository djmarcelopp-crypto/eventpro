import 'play_ai_authorization_lease.dart';
import 'play_consented_request_envelope_model.dart';
import 'play_consented_request_observation.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — prepare result with status × payload invariants.
class PlayConsentedRequestResult {
  factory PlayConsentedRequestResult({
    required PlayConsentedRequestStatus status,
    PlayAiAuthorizationLease? lease,
    PlayConsentedRequestEnvelope? envelope,
    required PlayConsentedRequestObservation observation,
    String? errorLabel,
  }) {
    final hasBoth = lease != null && envelope != null;
    final hasNeither = lease == null && envelope == null;
    switch (status) {
      case PlayConsentedRequestStatus.prepared:
      case PlayConsentedRequestStatus.alreadyPrepared:
        if (!hasBoth || envelope.leaseId != lease.id) {
          throw ArgumentError(
            'prepared/alreadyPrepared require aligned lease+envelope',
          );
        }
      case PlayConsentedRequestStatus.preparationInvalidated:
      case PlayConsentedRequestStatus.preparationConsumed:
      case PlayConsentedRequestStatus.capabilityDisabled:
      case PlayConsentedRequestStatus.prerequisitesUnavailable:
      case PlayConsentedRequestStatus.consentRequired:
      case PlayConsentedRequestStatus.destinationIneligible:
      case PlayConsentedRequestStatus.internalFallback:
        if (!hasNeither) {
          throw ArgumentError('$status must not carry lease/envelope');
        }
    }
    return PlayConsentedRequestResult._(
      status: status,
      lease: lease,
      envelope: envelope,
      observation: observation,
      errorLabel: errorLabel,
    );
  }

  const PlayConsentedRequestResult._({
    required this.status,
    required this.lease,
    required this.envelope,
    required this.observation,
    this.errorLabel,
  });

  final PlayConsentedRequestStatus status;
  final PlayAiAuthorizationLease? lease;
  final PlayConsentedRequestEnvelope? envelope;
  final PlayConsentedRequestObservation observation;
  final String? errorLabel;

  bool get hasPreparedEnvelope =>
      (status == PlayConsentedRequestStatus.prepared ||
          status == PlayConsentedRequestStatus.alreadyPrepared) &&
      lease != null &&
      envelope != null;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.name,
    'hasLease': lease != null,
    'hasEnvelope': envelope != null,
    'lease': lease?.toDeterministicMap(),
    'envelope': envelope?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'hasErrorLabel': errorLabel != null,
    'causesTransmission': false,
    'invokesProvider': false,
    'consumesConsent': false,
  };
}
