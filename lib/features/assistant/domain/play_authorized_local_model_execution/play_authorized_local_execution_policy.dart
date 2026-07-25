import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — immutable closed execution policy (v1).
class PlayAuthorizedLocalExecutionPolicy {
  const PlayAuthorizedLocalExecutionPolicy._();

  static const PlayAuthorizedLocalExecutionPolicy instance =
      PlayAuthorizedLocalExecutionPolicy._();

  static const int executionPolicyVersion = 1;
  static const int requestAdapterVersion = 1;

  static const String providerId = 'local.mock';
  static const String modelId = 'mock-text-v1';

  static const int maxTokens = 512;
  static const double temperature = 0;
  static const bool jsonMode = false;

  static const int maxPromptScalars = 16000;
  static const int maxOutputScalars = 4000;

  static const Duration healthTimeout = Duration(seconds: 3);
  static const Duration executionTimeout = Duration(seconds: 10);

  static const bool causesTransmission = false;
  static const bool invokesProvider = true;
  static const bool consumesConsent = true;
  static const bool persistsOutput = false;
  static const bool contentIsUntrustedModelOutput = true;

  /// Fixed task string (PT) — catalogued; not a public mutator.
  static const String groundedExplanationTaskPt =
      'Com base apenas no contexto estruturado e na instrução de sistema, '
      'produza uma explicação fundamentada em texto simples. '
      'Não invente fatos. Não proponha ações ERP. Não invoque tools.';

  static String get taskText => groundedExplanationTaskPt;

  static int get taskScalarCount => taskText.runes.length;

  static const String untrustedContextSchema = 'play.024.untrusted_context.v1';

  static bool supportsDestination(PlayAuthorizedLocalDestinationKind kind) =>
      kind == PlayAuthorizedLocalDestinationKind.localMock;

  /// Pure allowlist check for configured provider/model identity.
  /// Returns `configuredProviderMismatch` when divergent; otherwise `null`.
  static String? configuredIdentityErrorLabel({
    required String providerId,
    required String modelId,
  }) {
    if (providerId == PlayAuthorizedLocalExecutionPolicy.providerId &&
        modelId == PlayAuthorizedLocalExecutionPolicy.modelId) {
      return null;
    }
    return 'configuredProviderMismatch';
  }

  Map<String, Object?> toDeterministicMap() => {
    'executionPolicyVersion': executionPolicyVersion,
    'requestAdapterVersion': requestAdapterVersion,
    'providerId': providerId,
    'modelId': modelId,
    'maxTokens': maxTokens,
    'temperature': temperature,
    'jsonMode': jsonMode,
    'maxPromptScalars': maxPromptScalars,
    'maxOutputScalars': maxOutputScalars,
    'healthTimeoutSeconds': healthTimeout.inSeconds,
    'executionTimeoutSeconds': executionTimeout.inSeconds,
    'causesTransmission': causesTransmission,
    'invokesProvider': invokesProvider,
    'consumesConsent': consumesConsent,
    'persistsOutput': persistsOutput,
    'contentIsUntrustedModelOutput': contentIsUntrustedModelOutput,
    'taskScalarCount': taskScalarCount,
    'untrustedContextSchema': untrustedContextSchema,
  };
}
