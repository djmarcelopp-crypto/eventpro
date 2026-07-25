/// FEATURE-021 — immutable closed policy (no public mutators).
class PlayGroundedContextPolicy {
  const PlayGroundedContextPolicy._();

  static const PlayGroundedContextPolicy instance =
      PlayGroundedContextPolicy._();

  static const int policyVersion = 1;

  static const bool contentIsUntrustedData = true;
  static const bool contentMayInstructModel = false;
  static const bool externalTransmissionAllowed = false;
  static const bool requiresExplicitConsent = true;
  static const bool allowsToolExecution = false;
  static const bool allowsErpWrites = false;
  static const bool persistsContent = false;

  Map<String, Object?> toDeterministicMap() => {
    'policyVersion': policyVersion,
    'contentIsUntrustedData': contentIsUntrustedData,
    'contentMayInstructModel': contentMayInstructModel,
    'externalTransmissionAllowed': externalTransmissionAllowed,
    'requiresExplicitConsent': requiresExplicitConsent,
    'allowsToolExecution': allowsToolExecution,
    'allowsErpWrites': allowsErpWrites,
    'persistsContent': persistsContent,
  };
}
