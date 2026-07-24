import '../play_response_builder/play_response_blueprint.dart';

/// FEATURE-015 — input to the explorer facade (blueprint read-only).
class PlayEvidenceExplorerInput {
  const PlayEvidenceExplorerInput({
    required this.messageId,
    this.blueprint,
    this.correlationId,
  });

  final String messageId;
  final PlayResponseBlueprint? blueprint;
  final String? correlationId;

  bool get hasUsableBlueprint => blueprint != null && !blueprint!.empty;

  Map<String, Object?> toDeterministicMap() => {
    'messageId': messageId,
    'hasBlueprint': blueprint != null,
    'hasUsableBlueprint': hasUsableBlueprint,
    'hasCorrelationId': correlationId != null,
  };
}
