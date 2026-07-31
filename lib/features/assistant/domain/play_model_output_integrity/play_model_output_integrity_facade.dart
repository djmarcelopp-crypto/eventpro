import 'play_model_output_integrity_engine.dart';
import 'play_model_output_integrity_input.dart';
import 'play_model_output_integrity_observation.dart';
import 'play_model_output_integrity_result.dart';
import 'play_model_output_integrity_types.dart';

/// FEATURE-025 — capability-gated facade (exactly one review call per associate).
class LocalPlayModelOutputIntegrityFacade {
  LocalPlayModelOutputIntegrityFacade({
    required bool canPlayModelOutputIntegrity,
    DateTime Function()? clock,
    LocalPlayModelOutputIntegrityEngine? engine,
  }) : _enabled = canPlayModelOutputIntegrity,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayModelOutputIntegrityEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayModelOutputIntegrityEngine _engine;

  int _outputIntegrityReviewsCompleted = 0;
  int _outputIntegrityVerified = 0;
  int _outputIntegrityVerifiedWithCaution = 0;
  int _outputIntegrityRejected = 0;
  int _outputIntegrityNotApplicable = 0;
  int _outputIntegrityPrerequisitesUnavailable = 0;
  int _outputIntegrityCapabilityDisabled = 0;
  int _outputIntegrityFallbacks = 0;
  int _outputIntegrityOutputsSuppressed = 0;

  bool get isEnabled => _enabled;

  PlayModelOutputIntegrityObservation snapshotObservation({int? durationMs}) =>
      PlayModelOutputIntegrityObservation(
        outputIntegrityReviewsCompleted: _outputIntegrityReviewsCompleted,
        outputIntegrityVerified: _outputIntegrityVerified,
        outputIntegrityVerifiedWithCaution: _outputIntegrityVerifiedWithCaution,
        outputIntegrityRejected: _outputIntegrityRejected,
        outputIntegrityNotApplicable: _outputIntegrityNotApplicable,
        outputIntegrityPrerequisitesUnavailable:
            _outputIntegrityPrerequisitesUnavailable,
        outputIntegrityCapabilityDisabled: _outputIntegrityCapabilityDisabled,
        outputIntegrityFallbacks: _outputIntegrityFallbacks,
        outputIntegrityOutputsSuppressed: _outputIntegrityOutputsSuppressed,
        durationMs: durationMs,
      );

  /// Always callable; controller must not fabricate status to skip this.
  PlayModelOutputIntegrityResult review(PlayModelOutputIntegrityInput input) {
    final started = _clock().toUtc();
    try {
      if (!_enabled) {
        _outputIntegrityCapabilityDisabled++;
        return PlayModelOutputIntegrityResult(
          status: PlayModelOutputIntegrityStatus.capabilityDisabled,
          observation: _obs(started),
        );
      }

      final outcome = input.projectionOutcome;
      if (outcome is PlayModelOutputIntegrityProjectionUnavailable) {
        _outputIntegrityPrerequisitesUnavailable++;
        if (input.hasOutput) {
          _outputIntegrityOutputsSuppressed++;
        }
        return PlayModelOutputIntegrityResult(
          status: PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
          observation: _obs(started),
          errorLabel: outcome.reasonLabel,
        );
      }

      if (outcome is! PlayModelOutputIntegrityProjectionAvailable) {
        _outputIntegrityPrerequisitesUnavailable++;
        if (input.hasOutput) {
          _outputIntegrityOutputsSuppressed++;
        }
        return PlayModelOutputIntegrityResult(
          status: PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
          observation: _obs(started),
        );
      }

      final evaluated = _engine.evaluate(
        projection: outcome.projection,
        correlationKey: input.correlationKey,
        executionStatus: input.executionStatus,
      );

      _noteStatus(evaluated.status, reviewPresent: true);
      if (input.hasOutput && _suppressesOutputPresentation(evaluated.status)) {
        _outputIntegrityOutputsSuppressed++;
      }

      return PlayModelOutputIntegrityResult(
        status: evaluated.status,
        review: evaluated.review,
        observation: _obs(started),
      );
    } catch (e) {
      _outputIntegrityFallbacks++;
      if (input.hasOutput) {
        _outputIntegrityOutputsSuppressed++;
      }
      return PlayModelOutputIntegrityResult(
        status: PlayModelOutputIntegrityStatus.internalFallback,
        observation: _obs(started),
        errorLabel: e.runtimeType.toString(),
      );
    }
  }

  void _noteStatus(
    PlayModelOutputIntegrityStatus status, {
    required bool reviewPresent,
  }) {
    if (reviewPresent) {
      _outputIntegrityReviewsCompleted++;
    }
    switch (status) {
      case PlayModelOutputIntegrityStatus.verified:
        _outputIntegrityVerified++;
      case PlayModelOutputIntegrityStatus.verifiedWithCaution:
        _outputIntegrityVerifiedWithCaution++;
      case PlayModelOutputIntegrityStatus.rejected:
        _outputIntegrityRejected++;
      case PlayModelOutputIntegrityStatus.notApplicable:
        _outputIntegrityNotApplicable++;
      case PlayModelOutputIntegrityStatus.prerequisitesUnavailable:
        _outputIntegrityPrerequisitesUnavailable++;
      case PlayModelOutputIntegrityStatus.capabilityDisabled:
        _outputIntegrityCapabilityDisabled++;
      case PlayModelOutputIntegrityStatus.internalFallback:
        _outputIntegrityFallbacks++;
    }
  }

  PlayModelOutputIntegrityObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return snapshotObservation(durationMs: ms < 0 ? 0 : ms);
  }
}

bool _suppressesOutputPresentation(PlayModelOutputIntegrityStatus status) =>
    status == PlayModelOutputIntegrityStatus.prerequisitesUnavailable ||
    status == PlayModelOutputIntegrityStatus.internalFallback ||
    status == PlayModelOutputIntegrityStatus.rejected ||
    status == PlayModelOutputIntegrityStatus.notApplicable;
