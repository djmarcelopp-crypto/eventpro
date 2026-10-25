import 'alibaba_cloud_placeholder_guard.dart';

/// Credencial de acesso ao Alibaba Cloud Model Studio.
///
/// Carrega apenas a API key — nenhum outro dado sensível vive aqui. O
/// workspace e a região pertencem à configuração ([AlibabaCloudVisualConfig]).
class AlibabaCloudCredential {
  const AlibabaCloudCredential({
    required this.apiKey,
    this.source = 'build-env',
  });

  final String apiKey;
  final String source;

  bool get isUsable => AlibabaCloudPlaceholderGuard.isReal(apiKey);
}

/// Contrato da fonte de credencial Alibaba Cloud.
///
/// O adapter de renderização depende apenas desta abstração — implementações
/// podem vir do ambiente de build, de um keychain ou de um futuro serviço.
abstract interface class AlibabaCloudSecretProvider {
  AlibabaCloudCredential? resolve();
}

/// Fonte da credencial via variável de ambiente de build.
///
/// Lê `--dart-define=ALIBABA_CLOUD_API_KEY=...` em compile-time. Quando a
/// variável está ausente retorna `null` — o app nunca cai em uma chave
/// hardcoded e nenhum segredo é versionado (mesmo contrato fail-closed do
/// `LocalAssistantSecretProvider` do módulo de IA).
class LocalAlibabaCloudSecretProvider implements AlibabaCloudSecretProvider {
  const LocalAlibabaCloudSecretProvider();

  /// Nome do define lido em compile-time. Exposto para que o enlace com o
  /// arquivo de ambiente (`env.alibaba.json`) seja testável: um nome errado
  /// deixaria a integração em modo conceitual sem nenhum erro visível.
  static const String apiKeyDefineName = 'ALIBABA_CLOUD_API_KEY';

  @override
  AlibabaCloudCredential? resolve() {
    const apiKey = String.fromEnvironment(apiKeyDefineName);
    // Fail-closed também para o sentinela de preenchimento: sem esta guarda o
    // build de homologação anunciava uma chave e escolhia o provedor real.
    if (!AlibabaCloudPlaceholderGuard.isReal(apiKey)) {
      return null;
    }
    return AlibabaCloudCredential(apiKey: apiKey.trim());
  }
}
