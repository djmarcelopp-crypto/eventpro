import 'dart:convert';
import 'dart:io';

import 'package:eventpro/features/visual_preview/data/alibaba_cloud_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_config.dart';
import 'package:eventpro/features/visual_preview/data/alibaba_cloud_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _pngHeader = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

final _successBody = jsonEncode({
  'output': {
    'choices': [
      {
        'finish_reason': 'stop',
        'message': {
          'content': [
            {'image': 'https://img.example.com/render.png', 'type': 'image'},
          ],
          'role': 'assistant',
        },
      },
    ],
    'finished': true,
  },
  'usage': {'image_count': 1, 'size': '1280*1024'},
  'request_id': 'req-1',
});

void main() {
  group('AlibabaCloudVisualRenderProvider', () {
    test('gera a imagem e baixa os bytes do resultado', () async {
      final client = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response.bytes(_pngHeader, 200);
        }
        return http.Response(_successBody, 200);
      });

      final provider = _provider(client);
      final response = await provider.render(_request());

      expect(response.isSuccess, isTrue);
      expect(response.error, isNull);
      final result = response.result!;
      expect(result.isMock, isFalse);
      expect(result.mimeType, 'image/png');
      expect(result.imageBytes, _pngHeader);
      expect(result.durationMs, isNotNull);
    });

    test('enviar payload correto do wan2.7-image-pro', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response.bytes(_pngHeader, 200);
        }
        captured = request;
        return http.Response(_successBody, 200);
      });

      await _provider(client).render(_request(prompt: 'Palco premium dourado'));

      final request = captured!;
      expect(
        request.url.toString(),
        'https://ws-123.ap-southeast-1.maas.aliyuncs.com'
        '/api/v1/services/aigc/multimodal-generation/generation',
      );
      expect(request.headers['Authorization'], 'Bearer sk-test');
      expect(request.headers['Content-Type'], contains('application/json'));

      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(payload['model'], 'wan2.7-image-pro');
      final messages = (payload['input']! as Map)['messages'] as List;
      final content = (messages.first as Map)['content'] as List;
      expect((messages.first as Map)['role'], 'user');
      expect((content.first as Map)['text'], 'Palco premium dourado');

      final parameters = payload['parameters'] as Map;
      expect(parameters['size'], '1280*1024');
      expect(parameters['n'], 1);
      expect(parameters['watermark'], isFalse);
      // Perfil premium: thinking_mode ativo (default oficial e recomendado
      // para qualidade).
      expect(parameters['thinking_mode'], isTrue);
    });

    test('truncar prompt acima do limite documentado', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response.bytes(_pngHeader, 200);
        }
        captured = request;
        return http.Response(_successBody, 200);
      });

      final longPrompt = 'a' * 6000;
      await _provider(client).render(_request(prompt: longPrompt));

      final payload = jsonDecode(captured!.body) as Map<String, dynamic>;
      final messages = (payload['input']! as Map)['messages'] as List;
      final content = (messages.first as Map)['content'] as List;
      final text = (content.first as Map)['text'] as String;
      expect(text.length, AlibabaCloudVisualRenderProvider.maxPromptChars);
    });

    test('config ausente retorna missing_config', () async {
      final client = MockClient((request) async {
        return http.Response('{}', 200);
      });
      final provider = AlibabaCloudVisualRenderProvider(
        client: client,
        configResolver: _FixedConfigResolver(null),
        secretProvider: _FixedSecretProvider(
          const AlibabaCloudCredential(apiKey: 'sk-test'),
        ),
      );

      final response = await provider.render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'missing_config');
      expect(response.error?.retryable, isFalse);
    });

    test('API key ausente retorna missing_api_key', () async {
      final client = MockClient((request) async {
        return http.Response('{}', 200);
      });
      final provider = AlibabaCloudVisualRenderProvider(
        client: client,
        configResolver: _FixedConfigResolver(
          const AlibabaCloudVisualConfig(workspaceId: 'ws-123'),
        ),
        secretProvider: _FixedSecretProvider(null),
      );

      final response = await provider.render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'missing_api_key');
      expect(response.error?.retryable, isFalse);
    });

    test('erro 5xx do provedor é retentável', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'code': 'InternalError', 'message': 'Model busy'}),
          500,
        );
      });

      final response = await _provider(client).render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'provider_error');
      expect(response.error?.retryable, isTrue);
      expect(response.error?.message, contains('Model busy'));
    });

    test('erro 4xx do provedor não é retentável', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'code': 'InvalidParameter', 'message': 'size inválido'}),
          400,
        );
      });

      final response = await _provider(client).render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'provider_error');
      expect(response.error?.retryable, isFalse);
    });

    test('resposta inválida retorna invalid_response', () async {
      final client = MockClient((request) async {
        return http.Response('não é json', 200);
      });

      final response = await _provider(client).render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'invalid_response');
    });

    test('resposta sem imagem retorna invalid_response', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'output': {'choices': []},
          }),
          200,
        );
      });

      final response = await _provider(client).render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'invalid_response');
    });

    test('falha no download da imagem retorna image_download_failed', () async {
      final client = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response('not found', 404);
        }
        return http.Response(_successBody, 200);
      });

      final response = await _provider(client).render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'image_download_failed');
      expect(response.error?.retryable, isTrue);
    });

    test('falha de rede retorna provider_unavailable', () async {
      final client = _ThrowingClient(SocketException('connection refused'));

      final response = await _provider(client).render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'provider_unavailable');
      expect(response.error?.retryable, isTrue);
    });

    test('timeout retorna erro estruturado', () async {
      final client = MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response(_successBody, 200);
      });
      final provider = _provider(
        client,
        timeout: const Duration(milliseconds: 20),
      );

      final response = await provider.render(_request());

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'timeout');
      expect(response.error?.retryable, isTrue);
    });
  });
}

AlibabaCloudVisualRenderProvider _provider(
  http.Client client, {
  Duration timeout = AlibabaCloudVisualRenderProvider.defaultTimeout,
}) {
  return AlibabaCloudVisualRenderProvider(
    client: client,
    configResolver: _FixedConfigResolver(
      const AlibabaCloudVisualConfig(workspaceId: 'ws-123'),
    ),
    secretProvider: _FixedSecretProvider(
      const AlibabaCloudCredential(apiKey: 'sk-test'),
    ),
    timeout: timeout,
  );
}

VisualRenderRequest _request({String prompt = 'Palco premium dourado'}) {
  return VisualRenderRequest(
    brief: VisualBrief(
      factual: const VisualBriefFactual(eventName: 'Evento teste'),
      elements: const [],
      direction: const VisualDirection(),
      prompt: prompt,
    ),
    width: 1280,
    height: 1024,
  );
}

class _FixedConfigResolver implements AlibabaCloudVisualConfigResolver {
  const _FixedConfigResolver(this.config);

  final AlibabaCloudVisualConfig? config;

  @override
  AlibabaCloudVisualConfig? resolve() => config;
}

class _FixedSecretProvider implements AlibabaCloudSecretProvider {
  const _FixedSecretProvider(this.credential);

  final AlibabaCloudCredential? credential;

  @override
  AlibabaCloudCredential? resolve() => credential;
}

class _ThrowingClient extends http.BaseClient {
  _ThrowingClient(this.error);

  final Object error;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw error;
  }
}
