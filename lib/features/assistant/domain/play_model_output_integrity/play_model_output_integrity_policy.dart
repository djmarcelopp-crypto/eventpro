/// FEATURE-025 — immutable closed integrity policy (v1).
class PlayModelOutputIntegrityPolicy {
  const PlayModelOutputIntegrityPolicy._();

  static const PlayModelOutputIntegrityPolicy instance =
      PlayModelOutputIntegrityPolicy._();

  static const int policyVersion = 1;
  static const int supportedPolicyVersion = 1;

  static const bool causesTransmission = false;
  static const bool rewritesContent = false;
  static const bool persistsOutput = false;

  Map<String, Object?> toDeterministicMap() => {
    'policyVersion': policyVersion,
    'supportedPolicyVersion': supportedPolicyVersion,
    'causesTransmission': causesTransmission,
    'rewritesContent': rewritesContent,
    'persistsOutput': persistsOutput,
  };
}
