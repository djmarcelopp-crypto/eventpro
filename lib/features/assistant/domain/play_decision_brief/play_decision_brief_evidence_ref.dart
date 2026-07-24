import '../play_evidence_explorer/play_evidence_availability.dart';
import '../play_evidence_explorer/play_evidence_classification.dart';

/// FEATURE-016 — typed link to a FEATURE-015 evidence item (no routes).
class PlayDecisionBriefEvidenceRef {
  const PlayDecisionBriefEvidenceRef({
    required this.evidenceItemId,
    required this.classification,
    required this.evidenceAvailability,
  });

  final String evidenceItemId;
  final PlayEvidenceClassification classification;
  final PlayEvidenceAvailability evidenceAvailability;

  Map<String, Object?> toDeterministicMap() => {
    'evidenceItemId': evidenceItemId,
    'classification': classification.name,
    'evidenceAvailability': evidenceAvailability.name,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayDecisionBriefEvidenceRef &&
          other.evidenceItemId == evidenceItemId &&
          other.classification == classification &&
          other.evidenceAvailability == evidenceAvailability;

  @override
  int get hashCode =>
      Object.hash(evidenceItemId, classification, evidenceAvailability);
}
