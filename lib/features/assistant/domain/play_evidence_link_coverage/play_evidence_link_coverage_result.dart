import 'play_evidence_link_coverage_bundle.dart';
import 'play_evidence_link_coverage_observation.dart';
import 'play_evidence_link_coverage_status.dart';

/// FEATURE-019 — typed facade result.
class PlayEvidenceLinkCoverageResult {
  const PlayEvidenceLinkCoverageResult({
    required this.status,
    required this.observation,
    this.coverage,
    this.errorLabel,
  });

  final PlayEvidenceLinkCoverageStatus status;
  final PlayEvidenceLinkCoverage? coverage;
  final PlayEvidenceLinkCoverageObservation observation;
  final String? errorLabel;

  bool get hasPanelContent =>
      coverage != null &&
      !coverage!.empty &&
      (status == PlayEvidenceLinkCoverageStatus.available ||
          status == PlayEvidenceLinkCoverageStatus.partial);

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasCoverage': coverage != null,
    'coverage': coverage?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'altersReply': false,
    'altersEvidenceBundle': false,
    'altersDecisionBrief': false,
  };
}
