import 'play_follow_up_continuation.dart';
import 'play_follow_up_continuation_observation.dart';
import 'play_follow_up_continuation_status.dart';

/// FEATURE-018 — typed facade result.
class PlayFollowUpContinuationResult {
  const PlayFollowUpContinuationResult({
    required this.status,
    required this.observation,
    this.continuation,
    this.errorLabel,
  });

  final PlayFollowUpContinuationStatus status;
  final PlayFollowUpContinuation? continuation;
  final PlayFollowUpContinuationObservation observation;
  final String? errorLabel;

  bool get isAttached =>
      status == PlayFollowUpContinuationStatus.attached && continuation != null;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasContinuation': continuation != null,
    'continuation': continuation?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'errorLabel': errorLabel,
    'altersReply': false,
    'altersIntent': false,
    'altersPlan': false,
  };
}
