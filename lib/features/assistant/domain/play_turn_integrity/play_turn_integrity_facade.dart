import 'play_turn_integrity_engine.dart';
import 'play_turn_integrity_input.dart';
import 'play_turn_integrity_observation.dart';
import 'play_turn_integrity_report.dart';
import 'play_turn_integrity_result.dart';
import 'play_turn_integrity_status.dart';

/// FEATURE-020 — capability-gated facade (always callable once per turn).
class LocalPlayTurnIntegrityFacade {
  LocalPlayTurnIntegrityFacade({
    required bool canPlayTurnIntegrity,
    DateTime Function()? clock,
    LocalPlayTurnIntegrityEngine? engine,
  }) : _enabled = canPlayTurnIntegrity,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayTurnIntegrityEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayTurnIntegrityEngine _engine;

  int _turnIntegrityReportsBuilt = 0;
  int _turnIntegrityConsistent = 0;
  int _turnIntegrityLimited = 0;
  int _turnIntegrityInconsistent = 0;
  int _turnIntegrityIssuesBuilt = 0;
  int _turnIntegrityErrors = 0;
  int _turnIntegrityWarnings = 0;
  int _turnIntegrityFallbacks = 0;

  int get turnIntegrityReportsBuilt => _turnIntegrityReportsBuilt;
  int get turnIntegrityConsistent => _turnIntegrityConsistent;
  int get turnIntegrityLimited => _turnIntegrityLimited;
  int get turnIntegrityInconsistent => _turnIntegrityInconsistent;
  int get turnIntegrityIssuesBuilt => _turnIntegrityIssuesBuilt;
  int get turnIntegrityErrors => _turnIntegrityErrors;
  int get turnIntegrityWarnings => _turnIntegrityWarnings;
  int get turnIntegrityFallbacks => _turnIntegrityFallbacks;

  PlayTurnIntegrityResult compose(PlayTurnIntegrityInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayTurnIntegrityResult(
        status: PlayTurnIntegrityStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    if (!input.hasAnyArtifact) {
      return PlayTurnIntegrityResult(
        status: PlayTurnIntegrityStatus.noArtifacts,
        observation: _obs(started),
      );
    }
    try {
      final report = _engine.compose(input);
      _turnIntegrityReportsBuilt++;
      _turnIntegrityIssuesBuilt += report.issueCount;
      _turnIntegrityErrors += report.errorCount;
      _turnIntegrityWarnings += report.warningCount;

      final status = _statusFor(report);
      switch (status) {
        case PlayTurnIntegrityStatus.consistent:
          _turnIntegrityConsistent++;
        case PlayTurnIntegrityStatus.consistentWithLimitations:
          _turnIntegrityLimited++;
        case PlayTurnIntegrityStatus.inconsistent:
          _turnIntegrityInconsistent++;
        default:
          break;
      }

      return PlayTurnIntegrityResult(
        status: status,
        report: report,
        observation: _obs(started),
      );
    } catch (e) {
      _turnIntegrityFallbacks++;
      return PlayTurnIntegrityResult(
        status: PlayTurnIntegrityStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayTurnIntegrityStatus _statusFor(PlayTurnIntegrityReport report) {
    if (report.errorCount > 0) return PlayTurnIntegrityStatus.inconsistent;
    if (report.warningCount > 0) {
      return PlayTurnIntegrityStatus.consistentWithLimitations;
    }
    return PlayTurnIntegrityStatus.consistent;
  }

  PlayTurnIntegrityObservation snapshotObservation() =>
      PlayTurnIntegrityObservation(
        turnIntegrityReportsBuilt: _turnIntegrityReportsBuilt,
        turnIntegrityConsistent: _turnIntegrityConsistent,
        turnIntegrityLimited: _turnIntegrityLimited,
        turnIntegrityInconsistent: _turnIntegrityInconsistent,
        turnIntegrityIssuesBuilt: _turnIntegrityIssuesBuilt,
        turnIntegrityErrors: _turnIntegrityErrors,
        turnIntegrityWarnings: _turnIntegrityWarnings,
        turnIntegrityFallbacks: _turnIntegrityFallbacks,
      );

  PlayTurnIntegrityObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return PlayTurnIntegrityObservation(
      turnIntegrityReportsBuilt: _turnIntegrityReportsBuilt,
      turnIntegrityConsistent: _turnIntegrityConsistent,
      turnIntegrityLimited: _turnIntegrityLimited,
      turnIntegrityInconsistent: _turnIntegrityInconsistent,
      turnIntegrityIssuesBuilt: _turnIntegrityIssuesBuilt,
      turnIntegrityErrors: _turnIntegrityErrors,
      turnIntegrityWarnings: _turnIntegrityWarnings,
      turnIntegrityFallbacks: _turnIntegrityFallbacks,
      durationMs: ms < 0 ? 0 : ms,
    );
  }
}
