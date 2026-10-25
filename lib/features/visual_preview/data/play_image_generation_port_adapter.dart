import 'package:http/http.dart' as http;

import '../../assistant/domain/play_generated_image/play_generated_image.dart';
import '../../assistant/domain/play_generated_image/play_image_generation_port.dart';
import '../models/visual_brief.dart';
import '../models/visual_direction.dart';
import '../models/visual_render_request.dart';
import 'image_backend_secret_provider.dart';
import 'image_generation_settings.dart';
import 'openai_image_render_provider.dart';

/// IMG-1 — implementação da porta do assistente pelo módulo de imagem.
///
/// Fica aqui, e não no assistente, porque é aqui que o fornecedor é conhecido:
/// o assistente declara "preciso gerar uma imagem", o módulo de imagem sabe
/// *como*. Trocar OpenAI por outro provedor não deve tocar no Agent Core.
///
/// **Escopo atual: OpenAI.** O adapter do Alibaba continua existindo e funcional
/// para a tela de visualização de orçamento (seleção por `IMAGE_PROVIDER`), mas
/// o chat não o utiliza — a direção do produto é OpenAI no `generate_image`.
/// Isso é deliberado: um caminho de chat com dois fornecedores possíveis
/// significaria um usuário pedindo uma imagem e recebendo-a de um fornecedor
/// diferente do que a interface declarou.
///
/// **Falha fechada, sem mock.** Se o provedor real não estiver selecionado,
/// configurado e autorizado, [generate] devolve erro estruturado em vez de cair
/// no preview conceitual. Exibir um desenho local como se fosse a geração do
/// provedor pago é exatamente o que o produto proíbe.
class PlayImageGenerationPortAdapter implements PlayImageGenerationPort {
  PlayImageGenerationPortAdapter({
    required this.client,
    required this.settings,
    ImageBackendSecretProvider? secretProvider,
    DateTime Function()? clock,
  }) : _secretProvider =
           secretProvider ?? const LocalImageBackendSecretProvider(),
       _clock = clock ?? DateTime.now;

  final http.Client client;

  /// Configuração resolvida (provedor + custo + endpoint).
  final ImageGenerationSettings settings;

  final ImageBackendSecretProvider _secretProvider;
  final DateTime Function() _clock;

  @override
  String get providerId => settings.provider == ImageGenerationProviderId.openai
      ? OpenAiImageRenderProvider.providerId
      : 'none';

  @override
  bool get isConfigured {
    if (settings.provider != ImageGenerationProviderId.openai) {
      return false;
    }
    if (!settings.isOpenAiConfigured) {
      return false;
    }
    final credential = _secretProvider.resolve();
    return credential != null && credential.isUsable;
  }

  @override
  bool get isAuthorized => settings.paidGenerationAuthorized;

  /// Sempre `false`: este adapter nunca produz preview conceitual para o chat.
  @override
  bool get isMock => false;

  @override
  double? get estimatedCostUsd =>
      ImageGenerationSettings.estimatedCostUsdFor(settings.openAiQuality);

  @override
  Future<PlayImageGenerationOutcome> generate(
    PlayImageGenerationRequest request,
  ) async {
    if (!isConfigured) {
      return PlayImageGenerationOutcome.failed(
        errorCode: 'image_provider_not_configured',
        errorMessage:
            'A geração de imagem não está configurada neste ambiente.',
      );
    }
    if (!isAuthorized) {
      return PlayImageGenerationOutcome.failed(
        errorCode: 'image_generation_not_authorized',
        errorMessage:
            'A geração de imagem está pronta, mas o gasto não foi autorizado '
            'neste ambiente.',
      );
    }

    final provider = OpenAiImageRenderProvider(
      client: client,
      endpoint: settings.openAiEndpoint!,
      secretProvider: _secretProvider,
      model: settings.openAiModel,
      quality: settings.openAiQuality,
    );

    final response = await provider.render(
      VisualRenderRequest(
        brief: VisualBrief(
          factual: const VisualBriefFactual(),
          elements: const [],
          direction: const VisualDirection(),
          prompt: request.prompt,
        ),
        width: request.width,
        height: request.height,
        promptOverride: request.prompt,
      ),
    );

    if (!response.isSuccess || response.result == null) {
      final error = response.error;
      return PlayImageGenerationOutcome.failed(
        errorCode: error?.code ?? 'image_generation_failed',
        errorMessage:
            error?.message ?? 'Não foi possível gerar a imagem agora.',
        retryable: error?.retryable ?? true,
      );
    }

    final result = response.result!;
    return PlayImageGenerationOutcome.generated(
      PlayGeneratedImage(
        id: 'img-${_clock().microsecondsSinceEpoch}',
        bytes: result.imageBytes,
        mimeType: result.mimeType,
        prompt: request.prompt,
        providerId: providerId,
        createdAt: _clock().toUtc(),
        model: settings.openAiModel,
        size: ImageGenerationSettings.sizeFor(request.width, request.height),
        quality: settings.openAiQuality,
        isMock: result.isMock,
      ),
    );
  }
}
