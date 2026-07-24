import 'play_decision_brief_model.dart';
import 'play_decision_brief_observation.dart';
import 'play_decision_brief_status.dart';

/// FEATURE-016 — typed facade result.
class PlayDecisionBriefResult {
  const PlayDecisionBriefResult({
    required this.status,
    required this.observation,
    this.brief,
    this.errorLabel,
  });

  final PlayDecisionBriefStatus status;
  final PlayDecisionBrief? brief;
  final PlayDecisionBriefObservation observation;
  final String? errorLabel;

  /// Functional chip/panel only for available/partial — never for noBrief.
  bool get hasPanelContent =>
      status == PlayDecisionBriefStatus.available ||
      status == PlayDecisionBriefStatus.partial;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasBrief': brief != null,
    'brief': brief?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'altersReply': false,
    'altersBlueprint': false,
    'altersEvidence': false,
  };
}
