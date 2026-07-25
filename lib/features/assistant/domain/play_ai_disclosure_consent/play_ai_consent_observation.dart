/// FEATURE-022 — construction / interaction counters (no content).
class PlayAiConsentObservation {
  const PlayAiConsentObservation({
    required this.aiDisclosuresPrepared,
    required this.aiDisclosurePrerequisiteFailures,
    required this.aiDestinationRequired,
    required this.aiDestinationIneligible,
    required this.aiConsentFallbacks,
    required this.aiDisclosuresViewed,
    required this.aiConsentGranted,
    required this.aiConsentDenied,
    required this.aiConsentRevoked,
    required this.aiConsentInvalidated,
    this.durationMs,
  });

  final int aiDisclosuresPrepared;
  final int aiDisclosurePrerequisiteFailures;
  final int aiDestinationRequired;
  final int aiDestinationIneligible;
  final int aiConsentFallbacks;
  final int aiDisclosuresViewed;
  final int aiConsentGranted;
  final int aiConsentDenied;
  final int aiConsentRevoked;
  final int aiConsentInvalidated;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'aiDisclosuresPrepared': aiDisclosuresPrepared,
    'aiDisclosurePrerequisiteFailures': aiDisclosurePrerequisiteFailures,
    'aiDestinationRequired': aiDestinationRequired,
    'aiDestinationIneligible': aiDestinationIneligible,
    'aiConsentFallbacks': aiConsentFallbacks,
    'aiDisclosuresViewed': aiDisclosuresViewed,
    'aiConsentGranted': aiConsentGranted,
    'aiConsentDenied': aiConsentDenied,
    'aiConsentRevoked': aiConsentRevoked,
    'aiConsentInvalidated': aiConsentInvalidated,
    if (durationMs != null) 'durationMs': durationMs,
    'causesTransmission': false,
    'invokesProvider': false,
  };
}
