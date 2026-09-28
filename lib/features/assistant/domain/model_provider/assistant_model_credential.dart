/// C5.1 — runtime credential for an AI model provider.
///
/// A credential is **never** declared as a literal in source code, assets,
/// tests or git. It must always be supplied at runtime by an
/// [AssistantSecretProvider] (build-time environment, secure backend /
/// Edge Function, OS keychain, etc.).
///
/// This type deliberately exposes only opaque metadata in
/// [toDeterministicMap] — the token itself never crosses the observation
/// boundary.
class AssistantModelCredential {
  const AssistantModelCredential({
    required this.token,
    this.source,
    this.expiresAt,
  });

  final String token;
  final String? source;
  final DateTime? expiresAt;

  bool isExpiredAt(DateTime now) {
    if (expiresAt == null) return false;
    return !expiresAt!.toUtc().isAfter(now.toUtc());
  }

  bool get isUsable => token.isNotEmpty && !isExpiredAt(DateTime.now());

  Map<String, Object?> toDeterministicMap() => {
    'source': source,
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
    'hasToken': token.isNotEmpty,
  };
}

/// C5.1 — abstraction over wherever the app obtains an AI model credential.
///
/// The DeepSeek adapter depends on this interface, never on a secret literal.
/// A backend/Edge Function, build-time environment or OS keychain can
/// implement it later without changing any consumer.
abstract class AssistantSecretProvider {
  /// Returns a usable credential, or `null` when none is configured.
  Future<AssistantModelCredential?> resolve();
}
