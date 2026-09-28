import 'dart:convert';
import 'dart:io';

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_credential.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_role.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_provider_registry.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_assistant_provider_registry.dart';
import 'package:eventpro/features/assistant/services/local_assistant_provider_selector.dart';
import 'package:eventpro/features/assistant/services/local_mock_model_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _okBody =
    '{"id":"resp-1","model":"deepseek-chat","content":"Olá! Como posso ajudar?","finishReason":"stop","usage":{"promptTokens":12,"completionTokens":9,"totalTokens":21}}';

http.Response _okResponse() =>
    http.Response(_okBody, 200, headers: {'content-type': 'application/json'});

const _request = AssistantModelRequest(
  messages: [
    AssistantModelMessage(role: AssistantModelRole.user, content: 'Olá'),
  ],
);

class _FakeSecretProvider implements AssistantSecretProvider {
  const _FakeSecretProvider();

  @override
  Future<AssistantModelCredential?> resolve() async {
    return const AssistantModelCredential(token: 'test-token', source: 'test');
  }
}

class _NullSecretProvider implements AssistantSecretProvider {
  const _NullSecretProvider();

  @override
  Future<AssistantModelCredential?> resolve() async => null;
}

DeepSeekAssistantModelProvider _provider({
  http.Client? client,
  AssistantSecretProvider? secrets,
  String endpoint = 'https://backend.test/v1/djproai-model',
  DateTime Function()? clock,
  Duration timeout = const Duration(seconds: 30),
  AssistantModelProviderObserver? observer,
}) {
  return DeepSeekAssistantModelProvider(
    client: client ?? MockClient((_) async => _okResponse()),
    secretProvider: secrets ?? const _FakeSecretProvider(),
    endpointUrl: endpoint,
    clock: clock ?? () => DateTime.utc(2026, 8, 24, 12),
    timeout: timeout,
    observer: observer,
  );
}

void main() {
  group('C5.1 — DeepSeek adapter behind AssistantModelProviderPort', () {
    test('1. contrato básico do AIModelProvider: port + descriptor', () {
      final port = _provider();
      expect(port, isA<AssistantModelProviderPort>());
      expect(port.supportsJson(), isTrue);
      expect(port.supportsTools(), isFalse);
      expect(port.supportsVision(), isFalse);
      expect(port.supportsAudio(), isFalse);

      final descriptor = DeepSeekAssistantModelProvider.descriptor();
      expect(descriptor.id, DeepSeekAssistantModelProvider.providerId);
      expect(descriptor.name, 'DeepSeek');
      expect(descriptor.defaultModelId, 'deepseek-chat');
      expect(descriptor.models, isNotEmpty);
      expect(descriptor.metadata.origin, 'c5.1-deepseek');
    });

    test(
      '2. request válido envia payload normalizado ao backend seguro',
      () async {
        late Map<String, dynamic> capturedBody;
        late String capturedAuth;
        late String capturedUrl;
        final port = _provider(
          client: MockClient((request) async {
            capturedUrl = request.url.toString();
            capturedAuth = request.headers['Authorization'] ?? '';
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return _okResponse();
          }),
        );

        final response = await port.complete(
          const AssistantModelRequest(
            messages: [
              AssistantModelMessage(
                role: AssistantModelRole.system,
                content: 'Seja útil.',
              ),
              AssistantModelMessage(
                role: AssistantModelRole.user,
                content: 'Olá',
              ),
            ],
            modelId: 'deepseek-chat',
            temperature: 0.3,
            maxTokens: 128,
            jsonMode: true,
          ),
        );

        expect(response.isSuccess, isTrue);
        expect(capturedUrl, 'https://backend.test/v1/djproai-model');
        expect(capturedAuth, 'Bearer test-token');
        final messages = capturedBody['messages'] as List;
        expect(messages.first['role'], 'system');
        expect(messages.first['content'], 'Seja útil.');
        expect(messages.last['role'], 'user');
        expect(messages.last['content'], 'Olá');
        expect(capturedBody['model'], 'deepseek-chat');
        expect(capturedBody['temperature'], 0.3);
        expect(capturedBody['maxTokens'], 128);
        expect(capturedBody['jsonMode'], isTrue);
        expect(capturedBody['stream'], isFalse);
      },
    );

    test(
      '3. response válido é desserializado com content/usage/finish',
      () async {
        final response = await _provider().complete(_request);

        expect(response.isSuccess, isTrue);
        expect(response.content, 'Olá! Como posso ajudar?');
        expect(response.providerId, 'deepseek');
        expect(response.modelId, 'deepseek-chat');
        expect(response.finishReason, 'stop');
        expect(response.usage.promptTokens, 12);
        expect(response.usage.completionTokens, 9);
        expect(response.usage.totalTokens, 21);
        expect(response.error, isNull);
      },
    );

    test('4. erro estruturado em status HTTP não-2xx', () async {
      final port = _provider(
        client: MockClient(
          (_) async => http.Response(
            '{"error":{"code":"upstream","message":"boom"}}',
            500,
          ),
        ),
      );

      final response = await port.complete(_request);

      expect(response.isSuccess, isFalse);
      expect(response.content, isEmpty);
      expect(response.error, isNotNull);
      expect(response.error!.code, 'provider_error');
      expect(response.error!.retryable, isTrue);
      expect(response.error!.details, contains('status:500'));
      expect(response.error!.message, isNotEmpty);
    });

    test('5. timeout produz erro estruturado retryable', () async {
      final slow = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        return _okResponse();
      });
      final port = _provider(
        client: slow,
        timeout: const Duration(milliseconds: 5),
      );

      final response = await port.complete(_request);

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'timeout');
      expect(response.error?.retryable, isTrue);
    });

    test(
      '6. provider indisponível (falha de rede) vira erro estruturado',
      () async {
        final failing = MockClient(
          (_) async => throw http.ClientException('connection refused'),
        );
        final port = _provider(client: failing);

        final response = await port.complete(_request);

        expect(response.isSuccess, isFalse);
        expect(response.error?.code, 'provider_unavailable');
        expect(response.error?.retryable, isTrue);
      },
    );

    test('7. ausência de credencial nunca chega à rede', () async {
      var networkCalls = 0;
      final port = _provider(
        client: MockClient((_) async {
          networkCalls++;
          return _okResponse();
        }),
        secrets: const _NullSecretProvider(),
      );

      final response = await port.complete(_request);

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'missing_credential');
      expect(response.error?.retryable, isFalse);
      expect(networkCalls, 0);
    });

    test('8. usage/token metadata + observação com latência', () async {
      final observer = CollectingAssistantModelProviderObserver();
      final port = _provider(
        observer: observer,
        clock: () => DateTime.utc(2026, 8, 24, 12, 0, 1),
      );

      final response = await port.complete(_request);

      expect(response.usage.totalTokens, 21);
      expect(observer.records, hasLength(1));
      final observation = observer.records.single;
      expect(observation.providerId, 'deepseek');
      expect(observation.modelId, 'deepseek-chat');
      expect(observation.usage.totalTokens, 21);
      expect(observation.success, isTrue);
      expect(observation.operation, 'complete');
    });

    test(
      '9. troca de provider sem alterar consumidor (porta como contrato)',
      () async {
        Future<String> respond(AssistantModelProviderPort port) async {
          final response = await port.complete(_request);
          return response.content;
        }

        final registry = LocalAssistantProviderRegistry();
        registry.register(LocalMockProvider.registration());
        registry.register(
          DeepSeekAssistantModelProvider.registration(
            port: _provider(
              client: MockClient(
                (_) async => http.Response(
                  '{"id":"d","model":"deepseek-chat","content":"deepseek:Olá","finishReason":"stop"}',
                  200,
                ),
              ),
            ),
            priority: 10,
          ),
        );
        final selector = const LocalAssistantProviderSelector();

        final deepSeek = selector.select(
          registry: registry,
          criteria: const AssistantProviderSelectionCriteria(
            providerId: 'deepseek',
          ),
        )!;
        final mock = selector.select(
          registry: registry,
          criteria: const AssistantProviderSelectionCriteria(
            name: 'Local Mock',
          ),
        )!;

        expect(await respond(deepSeek.port), 'deepseek:Olá');
        expect(await respond(mock.port), 'mock:echo:Olá');
      },
    );

    test('10. nenhum segredo presente no código-fonte', () async {
      final providerSource = await File(
        'lib/features/assistant/services/deepseek_assistant_model_provider.dart',
      ).readAsString();
      final secretSource = await File(
        'lib/features/assistant/services/local_assistant_secret_provider.dart',
      ).readAsString();
      final credentialSource = await File(
        'lib/features/assistant/domain/model_provider/assistant_model_credential.dart',
      ).readAsString();
      final providerSourceRoot = await File(
        'lib/app/providers/ai_model_provider_provider.dart',
      ).readAsString();
      final gitignore = await File('.gitignore').readAsString();

      expect(providerSource, isNot(contains('sk-')));
      expect(providerSource, isNot(contains('apiKey')));
      expect(providerSource, isNot(contains('api_key')));
      expect(
        providerSource,
        isNot(RegExp(r'Bearer [A-Za-z0-9]{8,}')),
        reason: 'nenhum token literal pode seguir "Bearer "',
      );
      expect(secretSource, contains('String.fromEnvironment'));
      expect(secretSource, isNot(contains('sk-')));
      expect(credentialSource, isNot(contains('sk-')));
      expect(credentialSource, isNot(contains('"token": "')));
      expect(providerSourceRoot, isNot(contains('sk-')));
      expect(gitignore, contains('.env'));
    });

    test(
      '11. fallback seguro: erro estruturado, nunca sucesso falso',
      () async {
        final registry = LocalAssistantProviderRegistry();
        registry.register(LocalMockProvider.registration());
        registry.register(
          DeepSeekAssistantModelProvider.registration(port: _provider()),
        );
        final selector = const LocalAssistantProviderSelector();

        final fallback = selector.select(
          registry: registry,
          criteria: const AssistantProviderSelectionCriteria(
            requiredCapabilities: {AssistantModelCapability.vision},
            allowFallback: true,
          ),
        );
        expect(fallback?.reason, 'default_fallback');
        expect(
          fallback?.registration.provider.id,
          LocalMockProvider.defaultProviderId,
        );

        var networkCalls = 0;
        final noCredential = _provider(
          client: MockClient((_) async {
            networkCalls++;
            return _okResponse();
          }),
          secrets: const _NullSecretProvider(),
        );
        final failed = await noCredential.complete(_request);

        expect(failed.isSuccess, isFalse);
        expect(failed.error, isNotNull);
        expect(failed.content, isEmpty);
        expect(
          networkCalls,
          0,
          reason: 'falha do LLM nunca deve ser mascarada como resposta',
        );
      },
    );

    test('12. serialização/deserialização do contrato', () async {
      late Map<String, dynamic> capturedBody;
      final port = _provider(
        client: MockClient((request) async {
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            '{"id":"x","model":"deepseek-chat","content":"{\\"ok\\":true}","finishReason":"stop","usage":{"promptTokens":3,"completionTokens":2,"totalTokens":5}}',
            200,
          );
        }),
      );

      const request = AssistantModelRequest(
        messages: [
          AssistantModelMessage(
            role: AssistantModelRole.system,
            content: 'Responda JSON.',
          ),
          AssistantModelMessage(role: AssistantModelRole.user, content: 'Olá'),
        ],
        jsonMode: true,
      );
      final response = await port.complete(request);

      expect(capturedBody['jsonMode'], isTrue);
      expect((capturedBody['messages'] as List).first['role'], 'system');
      expect(response.usage.totalTokens, 5);
      expect(response.content, '{"ok":true}');
      expect(jsonEncode(response.toDeterministicMap()), isNotEmpty);
      expect(response.toDeterministicMap()['providerId'], 'deepseek');
    });

    test('stream e countTokens seguem o contrato da porta', () async {
      final port = _provider();
      final streamed = await port.stream(_request).toList();
      expect(streamed, hasLength(1));
      expect(streamed.single.isSuccess, isTrue);
      expect(await port.countTokens(_request), greaterThan(0));
    });

    test('health reporta degraded sem backend configurado', () async {
      final unconfigured = _provider(endpoint: '');
      final health = await unconfigured.health();
      expect(health.isHealthy, isFalse);

      final configured = _provider();
      final healthy = await configured.health();
      expect(healthy.isHealthy, isTrue);
    });
  });
}
