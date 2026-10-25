import 'dart:convert';
import 'dart:typed_data';

import 'package:eventpro/features/assistant/domain/play_generated_image/play_image_generation_port.dart';
import 'package:eventpro/features/visual_preview/data/image_backend_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/image_generation_settings.dart';
import 'package:eventpro/features/visual_preview/data/openai_image_render_provider.dart';
import 'package:eventpro/features/visual_preview/data/play_image_generation_port_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// O adapter da porta do assistente é **falha fechada**.
///
/// Sem provedor real configurado e autorizado ele devolve erro estruturado — não
/// cai no preview conceitual. Exibir um desenho local como se fosse a geração do
/// provedor pago é exatamente o defeito que o produto proíbe.
void main() {
  const token = 'token-de-aplicacao-real';
  const credential = ImageBackendCredential(bearer: token);
  final endpoint = Uri.parse(
    'https://abcdefgh.supabase.co/functions/v1/djproai-image',
  );
  final pngBytes = Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]);

  ImageGenerationSettings settings({
    ImageGenerationProviderId provider = ImageGenerationProviderId.openai,
    bool authorized = true,
    bool withEndpoint = true,
    String quality = 'medium',
  }) {
    return ImageGenerationSettings(
      provider: provider,
      paidGenerationAuthorized: authorized,
      openAiEndpoint: withEndpoint ? endpoint : null,
      openAiQuality: quality,
    );
  }

  PlayImageGenerationPortAdapter adapter({
    http.Client? client,
    ImageGenerationSettings? config,
    ImageBackendSecretProvider? secretProvider,
  }) {
    return PlayImageGenerationPortAdapter(
      client: client ?? MockClient((_) async => http.Response('{}', 200)),
      settings: config ?? settings(),
      secretProvider:
          secretProvider ?? const _FixedSecretProvider(credential),
    );
  }

  String successBody() => jsonEncode({
        'imageBase64': base64Encode(pngBytes),
        'mimeType': 'image/png',
      });

  group('pré-condições (sem rede)', () {
    test('sem provedor escolhido não está configurado', () {
      final port = adapter(
        client: _ExplodingClient(),
        config: settings(provider: ImageGenerationProviderId.none),
      );

      expect(port.isConfigured, isFalse);
      expect(port.isMock, isFalse);
      expect(port.providerId, 'none');
    });

    test('Alibaba não é substituto silencioso da OpenAI', () async {
      final port = adapter(
        client: _ExplodingClient(),
        config: settings(provider: ImageGenerationProviderId.alibaba),
      );

      expect(port.isConfigured, isFalse);

      final outcome = await port.generate(
        const PlayImageGenerationRequest(prompt: 'Palco'),
      );
      expect(outcome.succeeded, isFalse);
      expect(outcome.errorCode, 'image_provider_not_configured');
    });

    test('credencial sentinela de build não configura o provedor', () {
      final port = adapter(
        client: _ExplodingClient(),
        secretProvider: const _FixedSecretProvider(
          ImageBackendCredential(bearer: 'COLE_AQUI'),
        ),
      );

      expect(port.isConfigured, isFalse);
    });

    test('endpoint ausente não configura o provedor', () {
      final port = adapter(
        client: _ExplodingClient(),
        config: settings(withEndpoint: false),
      );

      expect(port.isConfigured, isFalse);
    });

    test('configurado mas sem autorização de custo não gera', () async {
      final port = adapter(
        client: _ExplodingClient(),
        config: settings(authorized: false),
      );

      expect(port.isConfigured, isTrue);
      expect(port.isAuthorized, isFalse);

      final outcome = await port.generate(
        const PlayImageGenerationRequest(prompt: 'Palco'),
      );

      expect(outcome.succeeded, isFalse);
      expect(outcome.errorCode, 'image_generation_not_authorized');
      expect(outcome.retryable, isFalse);
    });
  });

  group('geração', () {
    test('devolve a imagem com a identidade real do provedor', () async {
      final port = adapter(
        client: MockClient((_) async => http.Response(successBody(), 200)),
      );

      expect(port.isConfigured, isTrue);
      expect(port.isAuthorized, isTrue);
      expect(port.isMock, isFalse);
      expect(port.providerId, OpenAiImageRenderProvider.providerId);
      expect(port.estimatedCostUsd, 0.042);

      final outcome = await port.generate(
        const PlayImageGenerationRequest(
          prompt: 'Palco premium dourado',
          width: 1024,
          height: 1536,
        ),
      );

      expect(outcome.succeeded, isTrue);
      final image = outcome.image!;
      expect(image.bytes, pngBytes);
      expect(image.mimeType, 'image/png');
      expect(image.prompt, 'Palco premium dourado');
      expect(image.providerId, OpenAiImageRenderProvider.providerId);
      expect(image.model, ImageGenerationSettings.defaultOpenAiModel);
      expect(image.size, '1024x1536');
      expect(image.quality, 'medium');
      expect(image.isMock, isFalse);
      expect(image.hasBytes, isTrue);
      expect(image.id, isNotEmpty);
    });

    test('estimativa acompanha a qualidade configurada', () {
      expect(adapter(config: settings(quality: 'low')).estimatedCostUsd, 0.011);
      expect(
        adapter(config: settings(quality: 'high')).estimatedCostUsd,
        0.167,
      );
    });

    test('erro do backend chega como erro estruturado do domínio', () async {
      final port = adapter(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {
                'code': 'paid_generation_disabled',
                'message': 'disabled',
              },
            }),
            403,
          ),
        ),
      );

      final outcome = await port.generate(
        const PlayImageGenerationRequest(prompt: 'Palco'),
      );

      expect(outcome.succeeded, isFalse);
      expect(outcome.errorCode, 'paid_generation_disabled');
      expect(outcome.errorMessage, contains('custo'));
      expect(outcome.retryable, isFalse);
      expect(outcome.image, isNull);
    });

    test('o adapter devolve o prompt pedido, não um prompt inventado',
        () async {
      final port = adapter(
        client: MockClient((_) async => http.Response(successBody(), 200)),
      );

      final outcome = await port.generate(
        const PlayImageGenerationRequest(prompt: '  Cena com LED  '),
      );

      // O adapter não reescreve o pedido: o que o usuário pediu é o que foi
      // cobrado. A normalização fica com quem monta o pedido.
      expect(outcome.image!.prompt, '  Cena com LED  ');
    });
  });
}

class _FixedSecretProvider implements ImageBackendSecretProvider {
  const _FixedSecretProvider(this.credential);

  final ImageBackendCredential? credential;

  @override
  ImageBackendCredential? resolve() => credential;
}

/// Qualquer requisição neste cliente é falha: o caminho testado deve recusar
/// antes de tocar a rede.
class _ExplodingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw StateError(
      'chamada de rede disparada para ${request.url.host} quando ela não '
      'deveria acontecer',
    );
  }
}
