import 'multimodal_confidence.dart';
import 'multimodal_observation_type.dart';

/// FEATURE-002 — structured observation (evidence textual; never biometric).
class MultimodalObservation {
  const MultimodalObservation({
    required this.id,
    required this.type,
    required this.description,
    required this.confidence,
    required this.sourceInputId,
    required this.evidence,
    required this.createdAt,
  });

  final String id;
  final MultimodalObservationType type;
  final String description;
  final MultimodalConfidence confidence;
  final String sourceInputId;
  final String evidence;
  final DateTime createdAt;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'description': description,
    'confidence': confidence.toDeterministicMap(),
    'sourceInputId': sourceInputId,
    'evidence': evidence,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'biometric': false,
    'faceRecognition': false,
    'personIdentification': false,
  };
}
