import 'play_turn_integrity_observation.dart';
import 'play_turn_integrity_report.dart';
import 'play_turn_integrity_status.dart';

/// FEATURE-020 — typed facade result.
class PlayTurnIntegrityResult {
  const PlayTurnIntegrityResult({
    required this.status,
    required this.observation,
    this.report,
    this.errorLabel,
  });

  final PlayTurnIntegrityStatus status;
  final PlayTurnIntegrityReport? report;
  final PlayTurnIntegrityObservation observation;
  final String? errorLabel;

  /// Functional indicator chip (not necessarily expandable).
  bool get hasIndicator {
    switch (status) {
      case PlayTurnIntegrityStatus.consistent:
      case PlayTurnIntegrityStatus.consistentWithLimitations:
      case PlayTurnIntegrityStatus.inconsistent:
      case PlayTurnIntegrityStatus.internalFallback:
        return true;
      case PlayTurnIntegrityStatus.capabilityDisabled:
      case PlayTurnIntegrityStatus.noArtifacts:
        return false;
    }
  }

  /// Expandable panel with cataloged issues (not for consistent / internalFallback).
  bool get hasExpandablePanel {
    switch (status) {
      case PlayTurnIntegrityStatus.consistentWithLimitations:
      case PlayTurnIntegrityStatus.inconsistent:
        return report != null && report!.issues.isNotEmpty;
      case PlayTurnIntegrityStatus.consistent:
      case PlayTurnIntegrityStatus.internalFallback:
      case PlayTurnIntegrityStatus.capabilityDisabled:
      case PlayTurnIntegrityStatus.noArtifacts:
        return false;
    }
  }

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasReport': report != null,
    'report': report?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'altersReply': false,
    'altersUpstreamArtifacts': false,
  };
}
