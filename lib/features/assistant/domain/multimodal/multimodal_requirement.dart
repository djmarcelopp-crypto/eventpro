import 'multimodal_confidence.dart';

/// FEATURE-002 — extracted requirements (never auto-confirmed).
enum MultimodalRequirementType {
  equipment,
  structure,
  power,
  lighting,
  audio,
  video,
  connectivity,
  staff,
  transport,
  access,
  safety,
  schedule,
  capacity,
  layout,
  weatherProtection,
  other,
}

extension MultimodalRequirementTypeLabel on MultimodalRequirementType {
  String get labelPt => switch (this) {
    MultimodalRequirementType.equipment => 'EQUIPMENT',
    MultimodalRequirementType.structure => 'STRUCTURE',
    MultimodalRequirementType.power => 'POWER',
    MultimodalRequirementType.lighting => 'LIGHTING',
    MultimodalRequirementType.audio => 'AUDIO',
    MultimodalRequirementType.video => 'VIDEO',
    MultimodalRequirementType.connectivity => 'CONNECTIVITY',
    MultimodalRequirementType.staff => 'STAFF',
    MultimodalRequirementType.transport => 'TRANSPORT',
    MultimodalRequirementType.access => 'ACCESS',
    MultimodalRequirementType.safety => 'SAFETY',
    MultimodalRequirementType.schedule => 'SCHEDULE',
    MultimodalRequirementType.capacity => 'CAPACITY',
    MultimodalRequirementType.layout => 'LAYOUT',
    MultimodalRequirementType.weatherProtection => 'WEATHER_PROTECTION',
    MultimodalRequirementType.other => 'OTHER',
  };
}

enum MultimodalConfirmationStatus {
  unconfirmed,
  confirmed,
  rejected,
  needsClarification,
}

extension MultimodalConfirmationStatusLabel on MultimodalConfirmationStatus {
  String get labelPt => switch (this) {
    MultimodalConfirmationStatus.unconfirmed => 'UNCONFIRMED',
    MultimodalConfirmationStatus.confirmed => 'CONFIRMED',
    MultimodalConfirmationStatus.rejected => 'REJECTED',
    MultimodalConfirmationStatus.needsClarification => 'NEEDS_CLARIFICATION',
  };
}

class MultimodalRequirement {
  const MultimodalRequirement({
    required this.id,
    required this.type,
    required this.description,
    required this.confidence,
    this.quantity,
    this.unit,
    this.mandatory = false,
    this.sourceObservationIds = const [],
    this.confirmationStatus = MultimodalConfirmationStatus.unconfirmed,
  });

  final String id;
  final MultimodalRequirementType type;
  final String description;
  final double? quantity;
  final String? unit;
  final bool mandatory;
  final MultimodalConfidence confidence;
  final List<String> sourceObservationIds;
  final MultimodalConfirmationStatus confirmationStatus;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'description': description,
    'quantity': quantity,
    'unit': unit,
    'mandatory': mandatory,
    'confidence': confidence.toDeterministicMap(),
    'sourceObservationIds': sourceObservationIds,
    'confirmationStatus': confirmationStatus.labelPt,
    'autoConfirmed': false,
    'createsQuote': false,
  };
}
