import 'play_evidence_bundle.dart';
import 'play_evidence_explorer_observation.dart';
import 'play_evidence_explorer_status.dart';

/// FEATURE-015 — typed facade result.
class PlayEvidenceExplorerResult {
  const PlayEvidenceExplorerResult({
    required this.status,
    required this.observation,
    this.bundle,
    this.errorLabel,
  });

  final PlayEvidenceExplorerStatus status;
  final PlayEvidenceBundle? bundle;
  final PlayEvidenceExplorerObservation observation;
  final String? errorLabel;

  bool get hasPanelContent =>
      status == PlayEvidenceExplorerStatus.available ||
      status == PlayEvidenceExplorerStatus.partial;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasBundle': bundle != null,
    'bundle': bundle?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'altersReply': false,
    'altersBlueprint': false,
  };
}
