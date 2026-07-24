import 'play_guided_follow_ups_engine.dart';
import 'play_guided_follow_ups_input.dart';
import 'play_guided_follow_ups_observation.dart';
import 'play_guided_follow_ups_result.dart';
import 'play_guided_follow_ups_status.dart';

/// FEATURE-017 — capability-gated facade (always callable once per turn).
class LocalPlayGuidedFollowUpsFacade {
  LocalPlayGuidedFollowUpsFacade({
    required bool canPlayGuidedFollowUps,
    DateTime Function()? clock,
    LocalPlayGuidedFollowUpsEngine? engine,
  }) : _enabled = canPlayGuidedFollowUps,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayGuidedFollowUpsEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayGuidedFollowUpsEngine _engine;

  int _guidedFollowUpSetsBuilt = 0;
  int _guidedFollowUpsBuilt = 0;
  int _guidedFollowUpDuplicatesCollapsed = 0;
  int _guidedFollowUpLimitedSets = 0;
  int _guidedFollowUpEmptySets = 0;
  int _guidedFollowUpFallbacks = 0;

  int get guidedFollowUpSetsBuilt => _guidedFollowUpSetsBuilt;
  int get guidedFollowUpsBuilt => _guidedFollowUpsBuilt;
  int get guidedFollowUpDuplicatesCollapsed =>
      _guidedFollowUpDuplicatesCollapsed;
  int get guidedFollowUpLimitedSets => _guidedFollowUpLimitedSets;
  int get guidedFollowUpEmptySets => _guidedFollowUpEmptySets;
  int get guidedFollowUpFallbacks => _guidedFollowUpFallbacks;

  /// Always invoked once per PLAY turn — decisions live here, not in pipeline gates.
  PlayGuidedFollowUpsResult compose(PlayGuidedFollowUpsInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayGuidedFollowUpsResult(
        status: PlayGuidedFollowUpsStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    // R2: any present mismatched messageId / bilateral correlation conflict
    // invalidates the entire composition (no discard-and-continue).
    if (input.hasHardAlignmentConflict || !input.hasUsablePrerequisites) {
      return PlayGuidedFollowUpsResult(
        status: PlayGuidedFollowUpsStatus.prerequisitesUnavailable,
        observation: _obs(started),
      );
    }
    try {
      final set = _engine.compose(input);
      _guidedFollowUpDuplicatesCollapsed += set.duplicatesCollapsed;
      if (set.limited) {
        _guidedFollowUpLimitedSets++;
      }
      if (set.empty) {
        _guidedFollowUpEmptySets++;
        return PlayGuidedFollowUpsResult(
          status: PlayGuidedFollowUpsStatus.noFollowUps,
          followUps: set,
          observation: _obs(started),
        );
      }
      _guidedFollowUpSetsBuilt++;
      _guidedFollowUpsBuilt += set.items.length;
      return PlayGuidedFollowUpsResult(
        status: PlayGuidedFollowUpsStatus.available,
        followUps: set,
        observation: _obs(started),
      );
    } catch (e) {
      _guidedFollowUpFallbacks++;
      return PlayGuidedFollowUpsResult(
        status: PlayGuidedFollowUpsStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayGuidedFollowUpsObservation snapshotObservation() =>
      PlayGuidedFollowUpsObservation(
        guidedFollowUpSetsBuilt: _guidedFollowUpSetsBuilt,
        guidedFollowUpsBuilt: _guidedFollowUpsBuilt,
        guidedFollowUpDuplicatesCollapsed: _guidedFollowUpDuplicatesCollapsed,
        guidedFollowUpLimitedSets: _guidedFollowUpLimitedSets,
        guidedFollowUpEmptySets: _guidedFollowUpEmptySets,
        guidedFollowUpFallbacks: _guidedFollowUpFallbacks,
      );

  PlayGuidedFollowUpsObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return PlayGuidedFollowUpsObservation(
      guidedFollowUpSetsBuilt: _guidedFollowUpSetsBuilt,
      guidedFollowUpsBuilt: _guidedFollowUpsBuilt,
      guidedFollowUpDuplicatesCollapsed: _guidedFollowUpDuplicatesCollapsed,
      guidedFollowUpLimitedSets: _guidedFollowUpLimitedSets,
      guidedFollowUpEmptySets: _guidedFollowUpEmptySets,
      guidedFollowUpFallbacks: _guidedFollowUpFallbacks,
      durationMs: ms < 0 ? 0 : ms,
    );
  }
}
