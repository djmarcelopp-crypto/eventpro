import 'play_ai_authorization_lease.dart';
import 'play_consented_request_consent_projection.dart';
import 'play_consented_request_envelope_model.dart';
import 'play_consented_request_pack_projection.dart';

/// FEATURE-023 — prepare input (existing lease/envelope for domain idempotency).
class PlayConsentedRequestInput {
  const PlayConsentedRequestInput({
    required this.playMessageId,
    required this.activeConsentGeneration,
    this.packProjection,
    this.consentProjection,
    this.existingLease,
    this.existingEnvelope,
    this.correlationId,
  });

  final String playMessageId;
  final int activeConsentGeneration;
  final PlayConsentedRequestPackProjection? packProjection;
  final PlayConsentedRequestConsentProjection? consentProjection;
  final PlayAiAuthorizationLease? existingLease;
  final PlayConsentedRequestEnvelope? existingEnvelope;
  final String? correlationId;
}
