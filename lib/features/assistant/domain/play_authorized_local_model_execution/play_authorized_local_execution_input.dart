import 'play_authorized_local_execution_consent_projection.dart';
import 'play_authorized_local_execution_envelope_projection.dart';

/// FEATURE-024 — pure domain input for plan/payload build.
class PlayAuthorizedLocalExecutionInput {
  const PlayAuthorizedLocalExecutionInput({
    required this.playMessageId,
    required this.activeConsentGeneration,
    required this.consentProjection,
    required this.envelopeProjection,
    this.correlationId,
  });

  final String playMessageId;
  final int activeConsentGeneration;
  final PlayAuthorizedLocalExecutionConsentProjection? consentProjection;
  final PlayAuthorizedLocalExecutionEnvelopeProjection? envelopeProjection;
  final String? correlationId;
}
