import '../domain/model_provider/assistant_model_credential.dart';

/// C5.1 — secret provider backed by a build-time environment variable.
///
/// Reads `--dart-define=DJPROAI_SECRET=...` at compile time. When the variable
/// is absent the provider returns `null` (notConfigured) — the app never falls
/// back to a hardcoded key, and no secret is ever committed to the repository.
class LocalAssistantSecretProvider implements AssistantSecretProvider {
  const LocalAssistantSecretProvider();

  @override
  Future<AssistantModelCredential?> resolve() async {
    const token = String.fromEnvironment('DJPROAI_SECRET');
    if (token.trim().isEmpty) return null;
    return AssistantModelCredential(token: token.trim(), source: 'build-env');
  }
}
