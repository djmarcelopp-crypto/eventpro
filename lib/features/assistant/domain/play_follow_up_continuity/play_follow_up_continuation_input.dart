import 'play_follow_up_anchor.dart';
import 'play_follow_up_origin_state.dart';

/// FEATURE-018 — typed facade input (no rawText / no PlayMessageViewModel).
class PlayFollowUpContinuationInput {
  const PlayFollowUpContinuationInput({
    this.followUpAnchor,
    this.originState,
    this.userMessageId,
    this.playMessageId,
    this.correlationId,
  });

  final PlayFollowUpAnchor? followUpAnchor;
  final PlayFollowUpOriginState? originState;
  final String? userMessageId;
  final String? playMessageId;
  final String? correlationId;

  Map<String, Object?> toDeterministicMap() => {
    'hasAnchor': followUpAnchor != null,
    'originState': originState?.labelPt,
    'hasUserMessageId': userMessageId != null && userMessageId!.isNotEmpty,
    'hasPlayMessageId': playMessageId != null && playMessageId!.isNotEmpty,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
  };
}
