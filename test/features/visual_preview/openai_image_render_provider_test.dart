import 'dart:convert';
import 'dart:typed_data';

import 'package:eventpro/features/visual_preview/data/image_backend_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/openai_image_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// O adapter OpenAI fala com o **backend seguro**, nunca com `api.openai.com`.
///
/// Os testes travam isso de três formas: o host chamado é o do backend, a
/// credencial enviada é o token de aplicação (não uma chave `sk-`), e toda falha
/// do backend vira um erro estruturado em PT-BR com a decisão de retentativa
/// tomada pelo app.
void main() {
  final endpoint = Uri.parse(
    'https://abcdefgh.supabase.co/functions/v1/djproai-image',
  );
  final pngBytes = Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47, 0x0D]);

  VisualRenderRequest request({
    String prompt = 'Palco premium dourado',
    int width = 1024,
    int height = 1024,
  }) {
    return VisualRenderRequest(
      brief: VisualBrief(
        factual: const VisualBriefFactual(eventName: 'Evento teste'),
        elements: const [],
        direction: const VisualDirection(),
        prompt: prompt,
      ),
      width: width,
      height: height,
      promptOverride: prompt,
    );
  }

  OpenAiImageRenderProvider providerWith(
    http.Client client, {
    ImageBackendSecretProvider? secretProvider,
    String quality = 'medium',
    String model = 'gpt-image-1',
    Duration timeout = OpenAiImageRenderProvider.defaultTimeout,
  }) {
    return OpenAiImageRenderProvider(
      client: client,
      endpoint: endpoint,
      secretProvider:
          secretProvider ?? const _FixedSecretProvider(_usableCredential),
      quality: quality,
      model: model,
      timeout: timeout,
    );
  }

  String successBody({String mimeType = 'image/png'}) => jsonEncode({
        'imageBase64': base64Encode(pngBytes),
        'mimeType': mimeType,
      });

  group('sucesso', () {
    test('devolve os bytes reais e a identidade do provedor', () async {
      final response = await providerWith(
        MockClient((_) async => http.Response(successBody(), 200)),
      ).render(request());

      expect(response.isSuccess, isTrue);
      expect(response.result!.imageBytes, pngBytes);
      expect(response.result!.mimeType, 'image/png');
      expect(response.result!.isMock, isFalse);
      expect(response.error, isNull);
    });

    test('usa image/png quando o backend omite o mime type', () async {
      final response = await providerWith(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'imageBase64': base64Encode(pngBytes)}),
            200,
          ),
        ),
      ).render(request());

      expect(response.result!.mimeType, 'image/png');
    });

    test('identidade pública do adapter', () {
      final provider = providerWith(MockClient((_) async => http.Response('', 200)));
      expect(provider.id, OpenAiImageRenderProvider.providerId);
      expect(provider.displayName, contains('OpenAI'));
    });
  });

  group('requisição enviada', () {
    test('vai para o backend seguro e nunca para api.openai.com', () async {
      Uri? called;
      String? authorization;
      final provider = providerWith(
        MockClient((req) async {
          called = req.url;
          authorization = req.headers['Authorization'];
          return http.Response(successBody(), 200);
        }),
      );

      await provider.render(request());

      expect(called, endpoint);
      expect(called!.host, 'abcdefgh.supabase.co');
      expect(called!.host, isNot(contains('openai.com')));
      // O app prova quem é; a chave da OpenAI fica no servidor.
      expect(authorization, 'Bearer $_usableToken');
    });

    test('envia prompt, modelo, qualidade e o tamanho documentado', () async {
      Map<String, dynamic>? payload;
      final provider = providerWith(
        MockClient((req) async {
          payload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(successBody(), 200);
        }),
        quality: 'high',
        model: 'gpt-image-1',
      );

      await provider.render(
        request(prompt: 'Palco com LED', width: 1536, height: 1024),
      );

      expect(payload!['prompt'], 'Palco com LED');
      expect(payload!['model'], 'gpt-image-1');
      expect(payload!['quality'], 'high');
      expect(payload!['size'], '1536x1024');
    });

    test('trunca o prompt no limite do backend em vez de mandar demais',
        () async {
      Map<String, dynamic>? payload;
      final provider = providerWith(
        MockClient((req) async {
          payload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(successBody(), 200);
        }),
      );

      final huge = 'a' * (OpenAiImageRenderProvider.maxPromptChars + 5000);
      await provider.render(request(prompt: huge));

      expect(
        (payload!['prompt']! as String).length,
        OpenAiImageRenderProvider.maxPromptChars,
      );
    });
  });

  group('fail-closed sem credencial de backend', () {
    test('não toca a rede quando a credencial é sentinela de build', () async {
      final provider = providerWith(
        _ExplodingClient(),
        secretProvider: const _FixedSecretProvider(
          ImageBackendCredential(bearer: 'COLE_AQUI'),
        ),
      );

      final response = await provider.render(request());

      expect(response.isSuccess, isFalse);
      expect(response.error!.code, 'missing_backend_credential');
    });

    test('não toca a rede quando não há credencial alguma', () async {
      final provider = providerWith(
        _ExplodingClient(),
        secretProvider: const _FixedSecretProvider(null),
      );

      final response = await provider.render(request());

      expect(response.error!.code, 'missing_backend_credential');
    });
  });

  group('erros do backend viram erro estruturado', () {
    Future<http.Response> Function(http.Request) bodyFor(
      String code,
      int status, {
      String message = 'detalhe do backend',
    }) {
      return (_) async => http.Response(
            jsonEncode({
              'error': {'code': code, 'message': message},
            }),
            status,
          );
    }

    test('custo desligado no servidor é reportado como tal', () async {
      final response = await providerWith(
        MockClient(bodyFor('paid_generation_disabled', 403)),
      ).render(request());

      expect(response.error!.code, 'paid_generation_disabled');
      expect(response.error!.retryable, isFalse);
      expect(response.error!.message, contains('custo'));
    });

    test('credencial recusada é distinguível de configuração ausente',
        () async {
      final unauthorized = await providerWith(
        MockClient(bodyFor('unauthorized', 401)),
      ).render(request());
      expect(unauthorized.error!.code, 'backend_unauthorized');

      final notConfigured = await providerWith(
        MockClient(bodyFor('server_missing_credential', 503)),
      ).render(request());
      expect(notConfigured.error!.code, 'backend_not_configured');
    });

    test('pedido inválido traz a mensagem do backend', () async {
      final response = await providerWith(
        MockClient(
          bodyFor('invalid_request', 400, message: 'prompt is required.'),
        ),
      ).render(request());

      expect(response.error!.code, 'invalid_request');
      expect(response.error!.message, 'prompt is required.');
      expect(response.error!.retryable, isFalse);
    });

    test('resposta sem imagem não é sucesso', () async {
      final response = await providerWith(
        MockClient(bodyFor('empty_image', 502)),
      ).render(request());

      expect(response.isSuccess, isFalse);
      expect(response.error!.code, 'invalid_response');
      expect(response.error!.retryable, isTrue);
    });

    test('429 e 5xx do fornecedor são retentáveis; 400 não é', () async {
      final throttled = await providerWith(
        MockClient(bodyFor('provider_error', 429)),
      ).render(request());
      expect(throttled.error!.retryable, isTrue);

      final serverError = await providerWith(
        MockClient(bodyFor('provider_error', 503)),
      ).render(request());
      expect(serverError.error!.retryable, isTrue);
      expect(serverError.error!.code, 'provider_error');

      final badRequest = await providerWith(
        MockClient(bodyFor('provider_error', 400)),
      ).render(request());
      expect(badRequest.error!.retryable, isFalse);
    });

    test('corpo não-JSON continua sendo erro, com o status registrado',
        () async {
      final response = await providerWith(
        MockClient((_) async => http.Response('<html>502</html>', 502)),
      ).render(request());

      expect(response.error!.code, 'backend_error');
      expect(response.error!.retryable, isTrue);
      expect(response.error!.details, contains('status:502'));
    });
  });

  group('respostas malformadas', () {
    test('base64 inválido não vira imagem', () async {
      final response = await providerWith(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'imageBase64': 'não-é-base64-%%%'}),
            200,
          ),
        ),
      ).render(request());

      expect(response.isSuccess, isFalse);
      expect(response.error!.code, 'invalid_response');
    });

    test('imagem vazia não vira sucesso', () async {
      final response = await providerWith(
        MockClient(
          (_) async => http.Response(jsonEncode({'imageBase64': '   '}), 200),
        ),
      ).render(request());

      expect(response.isSuccess, isFalse);
      expect(response.error!.code, 'invalid_response');
    });
  });

  group('falhas de transporte', () {
    test('timeout é reportado como retentável', () async {
      final provider = providerWith(
        MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return http.Response(successBody(), 200);
        }),
        timeout: const Duration(milliseconds: 30),
      );

      final response = await provider.render(request());

      expect(response.error!.code, 'timeout');
      expect(response.error!.retryable, isTrue);
    });
  });
}

const String _usableToken = 'token-de-aplicacao-real';
const ImageBackendCredential _usableCredential =
    ImageBackendCredential(bearer: _usableToken);

class _FixedSecretProvider implements ImageBackendSecretProvider {
  const _FixedSecretProvider(this.credential);

  final ImageBackendCredential? credential;

  @override
  ImageBackendCredential? resolve() => credential;
}

/// Qualquer requisição neste cliente é falha: o adapter deveria recusar antes.
class _ExplodingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw StateError(
      'chamada de rede disparada para ${request.url.host} — a credencial '
      'deveria ter sido recusada antes de qualquer requisição',
    );
  }
}
