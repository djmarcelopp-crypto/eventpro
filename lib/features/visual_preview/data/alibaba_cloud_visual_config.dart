import 'alibaba_cloud_placeholder_guard.dart';

/// Configuração de conexão com o Alibaba Cloud Model Studio.
///
/// Modelo puro e imutável: não lê variáveis de ambiente — a resolução a
/// partir do ambiente é responsabilidade de um [AlibabaCloudVisualConfigResolver].
class AlibabaCloudVisualConfig {
  const AlibabaCloudVisualConfig({
    required this.workspaceId,
    this.region = defaultRegion,
    this.modelId = defaultModelId,
  });

  static const String defaultRegion = 'ap-southeast-1';
  static const String defaultModelId = 'wan2.7-image-pro';

  static const String _generationPath =
      '/api/v1/services/aigc/multimodal-generation/generation';

  /// Identificador do workspace do Model Studio (obrigatório).
  final String workspaceId;

  /// Região da API. Padrão: Singapore (`ap-southeast-1`).
  final String region;

  /// Modelo de geração de imagem usado no request.
  final String modelId;

  bool get isConfigured => AlibabaCloudPlaceholderGuard.isReal(workspaceId);

  /// Endpoint de geração do Model Studio:
  /// `https://{workspaceId}.{region}.maas.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation`
  Uri get generationEndpoint {
    final host = '${workspaceId.trim()}.${region.trim()}.maas.aliyuncs.com';
    return Uri.https(host, _generationPath);
  }
}

/// Contrato de resolução da configuração Alibaba Cloud.
abstract interface class AlibabaCloudVisualConfigResolver {
  AlibabaCloudVisualConfig? resolve();
}

/// Resolve a configuração a partir de variáveis de ambiente de build.
///
/// Lê `--dart-define=ALIBABA_CLOUD_WORKSPACE_ID=...` (obrigatório) e
/// `--dart-define=ALIBABA_CLOUD_REGION=...` (opcional; padrão Singapore).
/// Retorna `null` quando o workspace não está configurado — o app falha
/// fechado e a UI mantém o provider local.
class EnvAlibabaCloudVisualConfigResolver
    implements AlibabaCloudVisualConfigResolver {
  const EnvAlibabaCloudVisualConfigResolver();

  /// Nomes dos defines lidos em compile-time. Expostos para que o enlace com o
  /// arquivo de ambiente (`env.alibaba.json`) seja testável.
  static const String workspaceDefineName = 'ALIBABA_CLOUD_WORKSPACE_ID';
  static const String regionDefineName = 'ALIBABA_CLOUD_REGION';

  @override
  AlibabaCloudVisualConfig? resolve() {
    const workspaceId = String.fromEnvironment(workspaceDefineName);
    // Fail-closed também para o sentinela de preenchimento do build: um
    // workspace "COLE_SEU_WORKSPACE_ID_AQUI" não configura nada e fazia a
    // seleção escolher o provedor real.
    if (!AlibabaCloudPlaceholderGuard.isReal(workspaceId)) {
      return null;
    }
    const region = String.fromEnvironment(regionDefineName);
    return AlibabaCloudVisualConfig(
      workspaceId: workspaceId.trim(),
      region: region.trim().isEmpty
          ? AlibabaCloudVisualConfig.defaultRegion
          : region.trim(),
    );
  }
}
