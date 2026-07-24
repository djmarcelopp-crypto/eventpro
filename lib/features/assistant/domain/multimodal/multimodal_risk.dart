import 'multimodal_confidence.dart';

/// FEATURE-002 — multimodal risks (never trigger actions).
enum MultimodalRiskType {
  lowMediaQuality,
  incompleteInformation,
  conflictingInformation,
  unsafeStructure,
  electricalConcern,
  accessLimitation,
  insufficientSpace,
  weatherExposure,
  missingMeasurements,
  unidentifiedEquipment,
  unsupportedFormat,
  unknown,
}

extension MultimodalRiskTypeLabel on MultimodalRiskType {
  String get labelPt => switch (this) {
    MultimodalRiskType.lowMediaQuality => 'LOW_MEDIA_QUALITY',
    MultimodalRiskType.incompleteInformation => 'INCOMPLETE_INFORMATION',
    MultimodalRiskType.conflictingInformation => 'CONFLICTING_INFORMATION',
    MultimodalRiskType.unsafeStructure => 'UNSAFE_STRUCTURE',
    MultimodalRiskType.electricalConcern => 'ELECTRICAL_CONCERN',
    MultimodalRiskType.accessLimitation => 'ACCESS_LIMITATION',
    MultimodalRiskType.insufficientSpace => 'INSUFFICIENT_SPACE',
    MultimodalRiskType.weatherExposure => 'WEATHER_EXPOSURE',
    MultimodalRiskType.missingMeasurements => 'MISSING_MEASUREMENTS',
    MultimodalRiskType.unidentifiedEquipment => 'UNIDENTIFIED_EQUIPMENT',
    MultimodalRiskType.unsupportedFormat => 'UNSUPPORTED_FORMAT',
    MultimodalRiskType.unknown => 'UNKNOWN',
  };
}

enum MultimodalRiskSeverity { info, low, medium, high, critical }

extension MultimodalRiskSeverityLabel on MultimodalRiskSeverity {
  String get labelPt => switch (this) {
    MultimodalRiskSeverity.info => 'INFO',
    MultimodalRiskSeverity.low => 'LOW',
    MultimodalRiskSeverity.medium => 'MEDIUM',
    MultimodalRiskSeverity.high => 'HIGH',
    MultimodalRiskSeverity.critical => 'CRITICAL',
  };

  int get rank => switch (this) {
    MultimodalRiskSeverity.critical => 5,
    MultimodalRiskSeverity.high => 4,
    MultimodalRiskSeverity.medium => 3,
    MultimodalRiskSeverity.low => 2,
    MultimodalRiskSeverity.info => 1,
  };
}

class MultimodalRisk {
  const MultimodalRisk({
    required this.id,
    required this.type,
    required this.severity,
    required this.confidence,
    required this.description,
    this.sourceObservationIds = const [],
    this.requiresConfirmation = true,
    this.recommendedReview =
        'Revisar com o usuário antes de qualquer decisão operacional.',
  });

  final String id;
  final MultimodalRiskType type;
  final MultimodalRiskSeverity severity;
  final MultimodalConfidence confidence;
  final String description;
  final List<String> sourceObservationIds;
  final bool requiresConfirmation;
  final String recommendedReview;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'severity': severity.labelPt,
    'confidence': confidence.toDeterministicMap(),
    'description': description,
    'sourceObservationIds': sourceObservationIds,
    'requiresConfirmation': requiresConfirmation,
    'recommendedReview': recommendedReview,
    'executes': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}
