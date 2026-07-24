import 'play_follow_up_continuation_input.dart';
import 'play_follow_up_continuation_observation.dart';
import 'play_follow_up_continuation_result.dart';
import 'play_follow_up_continuation_status.dart';
import 'play_follow_up_continuity_engine.dart';

/// FEATURE-018 — capability-gated facade (always callable once per normal send).
class LocalPlayFollowUpContinuityFacade {
  LocalPlayFollowUpContinuityFacade({
    required bool canPlayFollowUpContinuity,
    DateTime Function()? clock,
    LocalPlayFollowUpContinuityEngine? engine,
  }) : _enabled = canPlayFollowUpContinuity,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayFollowUpContinuityEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayFollowUpContinuityEngine _engine;

  int _followUpContinuitiesAttached = 0;
  int _followUpContinuityNoPending = 0;
  int _followUpContinuityStale = 0;
  int _followUpContinuityMismatched = 0;
  int _followUpContinuityFallbacks = 0;

  int get followUpContinuitiesAttached => _followUpContinuitiesAttached;
  int get followUpContinuityNoPending => _followUpContinuityNoPending;
  int get followUpContinuityStale => _followUpContinuityStale;
  int get followUpContinuityMismatched => _followUpContinuityMismatched;
  int get followUpContinuityFallbacks => _followUpContinuityFallbacks;

  PlayFollowUpContinuationResult compose(PlayFollowUpContinuationInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayFollowUpContinuationResult(
        status: PlayFollowUpContinuationStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    try {
      final out = _engine.compose(input);
      switch (out.status) {
        case PlayFollowUpContinuationStatus.attached:
          _followUpContinuitiesAttached++;
        case PlayFollowUpContinuationStatus.noPendingAnchor:
          _followUpContinuityNoPending++;
        case PlayFollowUpContinuationStatus.staleAnchor:
          _followUpContinuityStale++;
        case PlayFollowUpContinuationStatus.mismatchedAnchor:
          _followUpContinuityMismatched++;
        case PlayFollowUpContinuationStatus.capabilityDisabled:
        case PlayFollowUpContinuationStatus.internalFallback:
          break;
      }
      return PlayFollowUpContinuationResult(
        status: out.status,
        continuation: out.continuation,
        observation: _obs(started),
      );
    } catch (e) {
      _followUpContinuityFallbacks++;
      return PlayFollowUpContinuationResult(
        status: PlayFollowUpContinuationStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayFollowUpContinuationObservation snapshotObservation() =>
      PlayFollowUpContinuationObservation(
        followUpContinuitiesAttached: _followUpContinuitiesAttached,
        followUpContinuityNoPending: _followUpContinuityNoPending,
        followUpContinuityStale: _followUpContinuityStale,
        followUpContinuityMismatched: _followUpContinuityMismatched,
        followUpContinuityFallbacks: _followUpContinuityFallbacks,
      );

  PlayFollowUpContinuationObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return PlayFollowUpContinuationObservation(
      followUpContinuitiesAttached: _followUpContinuitiesAttached,
      followUpContinuityNoPending: _followUpContinuityNoPending,
      followUpContinuityStale: _followUpContinuityStale,
      followUpContinuityMismatched: _followUpContinuityMismatched,
      followUpContinuityFallbacks: _followUpContinuityFallbacks,
      durationMs: ms < 0 ? 0 : ms,
    );
  }
}
