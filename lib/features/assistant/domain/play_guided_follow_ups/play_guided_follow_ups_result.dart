import 'play_guided_follow_ups_observation.dart';
import 'play_guided_follow_ups_set.dart';
import 'play_guided_follow_ups_status.dart';

/// FEATURE-017 — typed facade result.
class PlayGuidedFollowUpsResult {
  const PlayGuidedFollowUpsResult({
    required this.status,
    required this.observation,
    this.followUps,
    this.errorLabel,
  });

  final PlayGuidedFollowUpsStatus status;
  final PlayGuidedFollowUpsSet? followUps;
  final PlayGuidedFollowUpsObservation observation;
  final String? errorLabel;

  bool get hasChips =>
      status == PlayGuidedFollowUpsStatus.available &&
      followUps != null &&
      followUps!.items.isNotEmpty;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasFollowUps': followUps != null,
    'followUps': followUps?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'altersReply': false,
    'altersBlueprint': false,
    'altersEvidence': false,
    'altersDecisionBrief': false,
  };
}
