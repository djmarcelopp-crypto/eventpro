import 'multimodal_confidence.dart';

/// FEATURE-002 — analysis findings (never presented as absolute facts alone).
enum MultimodalFindingType {
  confirmedInformation,
  possibleInformation,
  missingInformation,
  conflictingInformation,
  requiresConfirmation,
  qualityLimitation,
  unsupportedContent,
}

extension MultimodalFindingTypeLabel on MultimodalFindingType {
  String get labelPt => switch (this) {
    MultimodalFindingType.confirmedInformation => 'CONFIRMED_INFORMATION',
    MultimodalFindingType.possibleInformation => 'POSSIBLE_INFORMATION',
    MultimodalFindingType.missingInformation => 'MISSING_INFORMATION',
    MultimodalFindingType.conflictingInformation => 'CONFLICTING_INFORMATION',
    MultimodalFindingType.requiresConfirmation => 'REQUIRES_CONFIRMATION',
    MultimodalFindingType.qualityLimitation => 'QUALITY_LIMITATION',
    MultimodalFindingType.unsupportedContent => 'UNSUPPORTED_CONTENT',
  };
}

class MultimodalFinding {
  const MultimodalFinding({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.confidence,
    this.relatedObservationIds = const [],
    this.requiresUserConfirmation = false,
  });

  final String id;
  final MultimodalFindingType type;
  final String title;
  final String description;
  final MultimodalConfidence confidence;
  final List<String> relatedObservationIds;
  final bool requiresUserConfirmation;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'title': title,
    'description': description,
    'confidence': confidence.toDeterministicMap(),
    'relatedObservationIds': relatedObservationIds,
    'requiresUserConfirmation': requiresUserConfirmation,
    'presentedAsFact': false,
  };
}
