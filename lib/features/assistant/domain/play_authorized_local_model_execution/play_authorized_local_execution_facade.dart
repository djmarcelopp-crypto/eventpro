import 'play_authorized_local_execution_engine.dart';
import 'play_authorized_local_execution_input.dart';
import 'play_authorized_local_execution_observation.dart';
import 'play_authorized_local_execution_result.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — capability-gated facade (domain counters only; no provider).
class LocalPlayAuthorizedLocalExecutionFacade {
  LocalPlayAuthorizedLocalExecutionFacade({
    required bool canPlayAuthorizedLocalModelExecution,
    LocalPlayAuthorizedLocalExecutionEngine? engine,
  }) : _enabled = canPlayAuthorizedLocalModelExecution,
       _engine = engine ?? const LocalPlayAuthorizedLocalExecutionEngine();

  final bool _enabled;
  final LocalPlayAuthorizedLocalExecutionEngine _engine;

  int _localExecutionAttempts = 0;
  int _localExecutionFallbacks = 0;
  int _localExecutionPromptBudgetExceeded = 0;
  int _localExecutionDestinationUnsupported = 0;

  LocalPlayAuthorizedLocalExecutionEngine get engine => _engine;
  bool get isEnabled => _enabled;

  PlayAuthorizedLocalExecutionObservation snapshotObservation({
    int providerHealthChecks = 0,
    int providerInvocations = 0,
    int localExecutionConsentsConsumed = 0,
    int localExecutionsCompleted = 0,
    int localExecutionProviderFailures = 0,
    int localExecutionTimeouts = 0,
    int localExecutionStaleDiscarded = 0,
    int localExecutionDoubleClicksBlocked = 0,
    int localExecutionRequestBuildFailures = 0,
    int localExecutionProviderUnavailable = 0,
    int? durationMs,
  }) => PlayAuthorizedLocalExecutionObservation(
    localExecutionAttempts: _localExecutionAttempts,
    providerHealthChecks: providerHealthChecks,
    providerInvocations: providerInvocations,
    localExecutionConsentsConsumed: localExecutionConsentsConsumed,
    localExecutionsCompleted: localExecutionsCompleted,
    localExecutionProviderFailures: localExecutionProviderFailures,
    localExecutionTimeouts: localExecutionTimeouts,
    localExecutionStaleDiscarded: localExecutionStaleDiscarded,
    localExecutionDoubleClicksBlocked: localExecutionDoubleClicksBlocked,
    localExecutionFallbacks: _localExecutionFallbacks,
    localExecutionPromptBudgetExceeded: _localExecutionPromptBudgetExceeded,
    localExecutionRequestBuildFailures: localExecutionRequestBuildFailures,
    localExecutionProviderUnavailable: localExecutionProviderUnavailable,
    localExecutionDestinationUnsupported: _localExecutionDestinationUnsupported,
    durationMs: durationMs,
  );

  PlayAuthorizedLocalExecutionResult captureFallback(Object error) {
    _localExecutionFallbacks++;
    return PlayAuthorizedLocalExecutionResult(
      status: PlayAuthorizedLocalExecutionStatus.internalFallback,
      errorLabel: error.runtimeType.toString(),
      observation: snapshotObservation(),
    );
  }

  /// Preflight plan/payload build. Does not invoke provider.
  PlayAuthorizedLocalEngineBuild prepare(
    PlayAuthorizedLocalExecutionInput input,
  ) {
    if (!_enabled) {
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.capabilityDisabled,
      );
    }
    _localExecutionAttempts++;
    try {
      final out = _engine.build(input);
      switch (out.status) {
        case PlayAuthorizedLocalExecutionStatus.promptBudgetExceeded:
          _localExecutionPromptBudgetExceeded++;
        case PlayAuthorizedLocalExecutionStatus.destinationUnsupported:
          _localExecutionDestinationUnsupported++;
        case null:
          break;
        default:
          break;
      }
      return out;
    } catch (e) {
      _localExecutionFallbacks++;
      return const PlayAuthorizedLocalEngineBuild(
        status: PlayAuthorizedLocalExecutionStatus.internalFallback,
      );
    }
  }

  PlayAuthorizedLocalExecutionResult terminalFromStatus({
    required PlayAuthorizedLocalExecutionStatus status,
    String? errorLabel,
    int providerHealthChecks = 0,
    int providerInvocations = 0,
    int localExecutionConsentsConsumed = 0,
    int localExecutionsCompleted = 0,
    int localExecutionProviderFailures = 0,
    int localExecutionTimeouts = 0,
    int localExecutionStaleDiscarded = 0,
    int localExecutionDoubleClicksBlocked = 0,
    int localExecutionRequestBuildFailures = 0,
    int localExecutionProviderUnavailable = 0,
  }) {
    return PlayAuthorizedLocalExecutionResult(
      status: status,
      errorLabel: errorLabel,
      observation: snapshotObservation(
        providerHealthChecks: providerHealthChecks,
        providerInvocations: providerInvocations,
        localExecutionConsentsConsumed: localExecutionConsentsConsumed,
        localExecutionsCompleted: localExecutionsCompleted,
        localExecutionProviderFailures: localExecutionProviderFailures,
        localExecutionTimeouts: localExecutionTimeouts,
        localExecutionStaleDiscarded: localExecutionStaleDiscarded,
        localExecutionDoubleClicksBlocked: localExecutionDoubleClicksBlocked,
        localExecutionRequestBuildFailures: localExecutionRequestBuildFailures,
        localExecutionProviderUnavailable: localExecutionProviderUnavailable,
      ),
    );
  }
}
