import 'play_follow_up_continuation.dart';
import 'play_follow_up_continuation_input.dart';
import 'play_follow_up_continuation_status.dart';
import 'play_follow_up_origin_state.dart';

/// FEATURE-018 — deterministic attach (no rawText; no consumed-anchor set).
class LocalPlayFollowUpContinuityEngine {
  const LocalPlayFollowUpContinuityEngine();

  /// Returns status + optional continuation. Never mutates global state.
  ({
    PlayFollowUpContinuationStatus status,
    PlayFollowUpContinuation? continuation,
  })
  compose(PlayFollowUpContinuationInput input) {
    final anchor = input.followUpAnchor;
    if (anchor == null) {
      return (
        status: PlayFollowUpContinuationStatus.noPendingAnchor,
        continuation: null,
      );
    }

    // R2: anchor present without originState → mismatched.
    final origin = input.originState;
    if (origin == null) {
      return (
        status: PlayFollowUpContinuationStatus.mismatchedAnchor,
        continuation: null,
      );
    }

    final userId = input.userMessageId;
    final playId = input.playMessageId;
    final corr = input.correlationId;
    if (userId == null ||
        playId == null ||
        corr == null ||
        userId.isEmpty ||
        playId.isEmpty ||
        corr.isEmpty) {
      return (
        status: PlayFollowUpContinuationStatus.mismatchedAnchor,
        continuation: null,
      );
    }
    if (userId == playId) {
      return (
        status: PlayFollowUpContinuationStatus.mismatchedAnchor,
        continuation: null,
      );
    }

    switch (origin) {
      case PlayFollowUpOriginState.stale:
        return (
          status: PlayFollowUpContinuationStatus.staleAnchor,
          continuation: null,
        );
      case PlayFollowUpOriginState.mismatched:
        return (
          status: PlayFollowUpContinuationStatus.mismatchedAnchor,
          continuation: null,
        );
      case PlayFollowUpOriginState.available:
        break;
    }

    final continuation = PlayFollowUpContinuation(
      anchor: anchor,
      userMessageId: userId,
      playMessageId: playId,
      correlationId: corr,
      status: PlayFollowUpContinuationStatus.attached,
    );
    return (
      status: PlayFollowUpContinuationStatus.attached,
      continuation: continuation,
    );
  }
}
