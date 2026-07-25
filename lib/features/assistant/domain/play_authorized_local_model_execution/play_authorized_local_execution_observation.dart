/// FEATURE-024 — cumulative observation counters (controller/facade).
class PlayAuthorizedLocalExecutionObservation {
  const PlayAuthorizedLocalExecutionObservation({
    required this.localExecutionAttempts,
    required this.providerHealthChecks,
    required this.providerInvocations,
    required this.localExecutionConsentsConsumed,
    required this.localExecutionsCompleted,
    required this.localExecutionProviderFailures,
    required this.localExecutionTimeouts,
    required this.localExecutionStaleDiscarded,
    required this.localExecutionDoubleClicksBlocked,
    required this.localExecutionFallbacks,
    required this.localExecutionPromptBudgetExceeded,
    required this.localExecutionRequestBuildFailures,
    required this.localExecutionProviderUnavailable,
    required this.localExecutionDestinationUnsupported,
    this.durationMs,
  });

  final int localExecutionAttempts;
  final int providerHealthChecks;
  final int providerInvocations;
  final int localExecutionConsentsConsumed;
  final int localExecutionsCompleted;
  final int localExecutionProviderFailures;
  final int localExecutionTimeouts;
  final int localExecutionStaleDiscarded;
  final int localExecutionDoubleClicksBlocked;
  final int localExecutionFallbacks;
  final int localExecutionPromptBudgetExceeded;
  final int localExecutionRequestBuildFailures;
  final int localExecutionProviderUnavailable;
  final int localExecutionDestinationUnsupported;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'localExecutionAttempts': localExecutionAttempts,
    'providerHealthChecks': providerHealthChecks,
    'providerInvocations': providerInvocations,
    'localExecutionConsentsConsumed': localExecutionConsentsConsumed,
    'localExecutionsCompleted': localExecutionsCompleted,
    'localExecutionProviderFailures': localExecutionProviderFailures,
    'localExecutionTimeouts': localExecutionTimeouts,
    'localExecutionStaleDiscarded': localExecutionStaleDiscarded,
    'localExecutionDoubleClicksBlocked': localExecutionDoubleClicksBlocked,
    'localExecutionFallbacks': localExecutionFallbacks,
    'localExecutionPromptBudgetExceeded': localExecutionPromptBudgetExceeded,
    'localExecutionRequestBuildFailures': localExecutionRequestBuildFailures,
    'localExecutionProviderUnavailable': localExecutionProviderUnavailable,
    'localExecutionDestinationUnsupported':
        localExecutionDestinationUnsupported,
    'hasDurationMs': durationMs != null,
    'causesTransmission': false,
    'persistsOutput': false,
    'contentIsUntrustedModelOutput': true,
  };
}
