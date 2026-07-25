import 'play_grounded_context_pack_model.dart';
import 'play_grounded_context_pack_observation.dart';
import 'play_grounded_context_pack_status.dart';

/// FEATURE-021 — typed facade result.
class PlayGroundedContextPackResult {
  const PlayGroundedContextPackResult({
    required this.status,
    required this.observation,
    this.pack,
    this.errorLabel,
  });

  final PlayGroundedContextPackStatus status;
  final PlayGroundedContextPack? pack;
  final PlayGroundedContextPackObservation observation;
  final String? errorLabel;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.name,
    'hasPack': pack != null,
    'pack': pack?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'externalTransmissionAllowed': false,
    'altersReply': false,
  };
}
