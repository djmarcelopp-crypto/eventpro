import 'play_ai_consent_destination.dart';
import 'play_ai_consent_pack_projection.dart';

/// FEATURE-022 — prepare input (projection only; never pack result).
///
/// Disclosure preparation does not authorize and therefore does not carry
/// consent generation — generation lives only on controller decisions/receipts.
class PlayAiConsentPrepareInput {
  const PlayAiConsentPrepareInput({
    required this.playMessageId,
    required this.projection,
    this.correlationId,
    this.destination,
  });

  final String playMessageId;
  final String? correlationId;
  final PlayAiConsentPackProjection? projection;
  final PlayAiConsentDestination? destination;
}
