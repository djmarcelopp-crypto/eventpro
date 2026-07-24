import 'play_evidence_availability.dart';
import 'play_evidence_link_intent.dart';

/// FEATURE-015 — source metadata without concrete routes.
class PlayEvidenceSourceRef {
  const PlayEvidenceSourceRef({
    required this.sourceType,
    required this.sourceId,
    required this.label,
  });

  final String sourceType;
  final String sourceId;
  final String label;

  Map<String, Object?> toDeterministicMap() => {
    'sourceType': sourceType,
    'sourceIdLength': sourceId.length,
    'labelLength': label.length,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceSourceRef &&
          other.sourceType == sourceType &&
          other.sourceId == sourceId &&
          other.label == label;

  @override
  int get hashCode => Object.hash(sourceType, sourceId, label);
}

/// FEATURE-015 — optional link intent + availability (not a path).
class PlayEvidenceLink {
  const PlayEvidenceLink({required this.availability, this.intent});

  final PlayEvidenceLinkAvailability availability;
  final PlayEvidenceLinkIntent? intent;

  Map<String, Object?> toDeterministicMap() => {
    'availability': availability.name,
    'hasIntent': intent != null,
    'intent': intent?.toDeterministicMap(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceLink &&
          other.availability == availability &&
          other.intent == intent;

  @override
  int get hashCode => Object.hash(availability, intent);
}
