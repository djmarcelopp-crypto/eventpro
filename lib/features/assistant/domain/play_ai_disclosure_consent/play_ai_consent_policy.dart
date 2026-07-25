/// FEATURE-022 — immutable closed policy (no public mutators).
class PlayAiConsentPolicy {
  const PlayAiConsentPolicy._();

  static const PlayAiConsentPolicy instance = PlayAiConsentPolicy._();

  static const int policyVersion = 1;

  static const bool causesTransmission = false;
  static const bool invokesProvider = false;
  static const bool persistsConsent = false;
  static const bool allowsGlobalAuthorization = false;
  static const bool allowsRememberChoice = false;
  static const bool requiresExplicitConsent = true;
  static const bool requiresTypedDestination = true;
  static const bool blocksUnknownRemoteMetadata = true;
  static const bool singleFutureUseOnly = true;
  static const bool contentIsUntrustedData = true;

  Map<String, Object?> toDeterministicMap() => {
    'policyVersion': policyVersion,
    'causesTransmission': causesTransmission,
    'invokesProvider': invokesProvider,
    'persistsConsent': persistsConsent,
    'allowsGlobalAuthorization': allowsGlobalAuthorization,
    'allowsRememberChoice': allowsRememberChoice,
    'requiresExplicitConsent': requiresExplicitConsent,
    'requiresTypedDestination': requiresTypedDestination,
    'blocksUnknownRemoteMetadata': blocksUnknownRemoteMetadata,
    'singleFutureUseOnly': singleFutureUseOnly,
    'contentIsUntrustedData': contentIsUntrustedData,
  };
}
