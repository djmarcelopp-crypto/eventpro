/// FEATURE-023 — cumulative observation counters.
class PlayConsentedRequestObservation {
  const PlayConsentedRequestObservation({
    required this.consentedRequestsPrepared,
    required this.authorizationLeasesIssued,
    required this.requestSegmentsPrepared,
    required this.requestScalarsPrepared,
    required this.requestPreparationPrerequisiteFailures,
    required this.requestConsentRequired,
    required this.requestDestinationIneligible,
    required this.requestPreparationReused,
    required this.requestPreparationFallbacks,
    required this.requestPreparationsInvalidated,
    required this.requestPreparationsConsumed,
    required this.requestPreparationRequested,
    this.durationMs,
  });

  final int consentedRequestsPrepared;
  final int authorizationLeasesIssued;
  final int requestSegmentsPrepared;
  final int requestScalarsPrepared;
  final int requestPreparationPrerequisiteFailures;
  final int requestConsentRequired;
  final int requestDestinationIneligible;
  final int requestPreparationReused;
  final int requestPreparationFallbacks;
  final int requestPreparationsInvalidated;
  final int requestPreparationsConsumed;
  final int requestPreparationRequested;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'consentedRequestsPrepared': consentedRequestsPrepared,
    'authorizationLeasesIssued': authorizationLeasesIssued,
    'requestSegmentsPrepared': requestSegmentsPrepared,
    'requestScalarsPrepared': requestScalarsPrepared,
    'requestPreparationPrerequisiteFailures':
        requestPreparationPrerequisiteFailures,
    'requestConsentRequired': requestConsentRequired,
    'requestDestinationIneligible': requestDestinationIneligible,
    'requestPreparationReused': requestPreparationReused,
    'requestPreparationFallbacks': requestPreparationFallbacks,
    'requestPreparationsInvalidated': requestPreparationsInvalidated,
    'requestPreparationsConsumed': requestPreparationsConsumed,
    'requestPreparationRequested': requestPreparationRequested,
    'hasDurationMs': durationMs != null,
    'causesTransmission': false,
    'invokesProvider': false,
    'consumesConsent': false,
  };
}
