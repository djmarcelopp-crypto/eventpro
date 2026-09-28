import 'dart:convert';

import 'package:eventpro/app/providers/ai_model_provider_provider.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_credential.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_role.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_provider_registry.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_assistant_provider_selector.dart';
import 'package:eventpro/features/assistant/services/local_mock_model_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// C5.2 — primeira conversa com DeepSeek, exercitada de forma determinística.
//
// O MockClient simula o backend seguro (Edge Function djproai-model) que
// responde com o contrato normalizado já produzido pelo DeepSeek. Os cenários
// provam request/response/parsing/usage/metadata/latência/erros/segurança sem
// rede real e sem credenciais versionadas. A conectividade real é o arquivo
// deepseek_connectivity_test.dart (env-gated).

const _mockEndpoint = 'https://backend.test/v1/djproai-model';

const _olharResponse =
    '{"id":"resp-olhar","model":"deepseek-chat","content":"Olá! Sou uma IA generativa. Como posso ajudar hoje?","finishReason":"stop","usage":{"promptTokens":8,"completionTokens":11,"totalTokens":19}}';

const _quemResponse =
    '{"id":"resp-quem","model":"deepseek-chat","content":"Sou um assistente de IA que processa linguagem natural para responder perguntas.","finishReason":"stop","usage":{"promptTokens":14,"completionTokens":15,"totalTokens":29}}';

http.Response _json(String body, {int status = 200}) =>
    http.Response(body, status, headers: {'content-type': 'application/json'});

class _FakeSecretProvider implements AssistantSecretProvider {
  const _FakeSecretProvider({this.token = 'test-token-xyz'});

  final String token;

  @override
  Future<AssistantModelCredential?> resolve() async {
    return AssistantModelCredential(token: token, source: 'test');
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
  String? endpoint = _mockEndpoint,
  DateTime Function()? clock,
  Duration timeout = const Duration(seconds: 30),
  AssistantModelProviderObserver? observer,
}) {
  return DeepSeekAssistantModelProvider(
    client:
        client ??
        MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final messages = body['messages'] as List;
          final userCount = messages
              .where((m) => (m as Map)['role'] == 'user')
              .length;
          return _json(userCount > 1 ? _quemResponse : _olharResponse);
        }),
    secretProvider: secrets ?? const _FakeSecretProvider(),
    endpointUrl: endpoint,
    clock: clock ?? () => DateTime.utc(2026, 8, 24, 12),
    timeout: timeout,
    observer: observer,
  );
}

const _olaRequest = AssistantModelRequest(
  messages: [
    AssistantModelMessage(role: AssistantModelRole.user, content: 'Olá'),
  ],
);

void main() {
  group('C5.2 — primeira conversa real com DeepSeek', () {
    test('1. mensagem "Olá" gera request correto ao backend seguro', () async {
      late Map<String, dynamic> capturedBody;
      late String capturedUrl;
      final port = _provider(
        client: MockClient((request) async {
          capturedUrl = request.url.toString();
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return _json(_olharResponse);
        }),
      );

      final response = await port.complete(_olaRequest);

      expect(capturedUrl, _mockEndpoint);
      final messages = capturedBody['messages'] as List;
      expect(messages, hasLength(1));
      expect((messages.first as Map)['role'], 'user');
      expect((messages.first as Map)['content'], 'Olá');
      expect(capturedBody['stream'], isFalse);
      expect(response.isSuccess, isTrue);
    });

    test('2. resposta textual válida com conteúdo real', () async {
      final response = await _provider().complete(_olaRequest);

      expect(response.isSuccess, isTrue);
      expect(response.content, isNotEmpty);
      expect(
        response.content,
        'Olá! Sou uma IA generativa. Como posso ajudar hoje?',
      );
      expect(response.error, isNull);
    });

    test('3. segunda pergunta é processada com respostas distintas', () async {
      final port = _provider();
      final second = await port.complete(
        const AssistantModelRequest(
          messages: [
            AssistantModelMessage(
              role: AssistantModelRole.user,
              content: 'Olá',
            ),
            AssistantModelMessage(
              role: AssistantModelRole.user,
              content: 'Explique em uma frase o que você é.',
            ),
          ],
        ),
      );

      expect(second.isSuccess, isTrue);
      expect(second.content, isNotEmpty);
      expect(
        second.content,
        'Sou um assistente de IA que processa linguagem natural para '
        'responder perguntas.',
      );
      expect(second.content, isNot(_olharResponse));
    });

    test('4. parsing da resposta: id, model, finishReason, conteúdo', () async {
      final response = await _provider().complete(_olaRequest);

      expect(response.id, 'resp-olhar');
      expect(response.modelId, 'deepseek-chat');
      expect(response.finishReason, 'stop');
      expect(response.content, isNotEmpty);
      expect(response.providerId, DeepSeekAssistantModelProvider.providerId);
    });

    test('5. usage: input/output/total tokens capturados', () async {
      final response = await _provider().complete(_olaRequest);

      expect(response.usage.promptTokens, 8);
      expect(response.usage.completionTokens, 11);
      expect(response.usage.totalTokens, 19);
      expect(
        response.usage.promptTokens + response.usage.completionTokens,
        response.usage.totalTokens,
      );
    });

    test('6. metadata: provider, modelo e origem do contrato', () async {
      final response = await _provider().complete(_olaRequest);
      final map = response.toDeterministicMap();

      expect(map['providerId'], 'deepseek');
      expect(map['modelId'], 'deepseek-chat');
      expect(response.metadata, isA<AssistantModelMetadata>());
      final descriptor = DeepSeekAssistantModelProvider.descriptor();
      expect(descriptor.metadata.origin, 'c5.1-deepseek');
    });

    test('7. latência capturada na observação de uso', () async {
      final observer = CollectingAssistantModelProviderObserver();
      final port = _provider(
        observer: observer,
        clock: () => DateTime.utc(2026, 8, 24, 12, 0, 1),
      );

      final response = await port.complete(_olaRequest);

      expect(observer.records, hasLength(1));
      final observation = observer.records.single;
      expect(observation.operation, 'complete');
      expect(observation.providerId, 'deepseek');
      expect(observation.modelId, response.modelId);
      expect(observation.latencyMs, greaterThanOrEqualTo(0));
      expect(observation.usage.totalTokens, 19);
      expect(observation.success, isTrue);
    });

    test('8. HTTP error → erro estruturado sem stack trace', () async {
      final port = _provider(
        client: MockClient(
          (_) async => _json(
            '{"error":{"code":"upstream","message":"rate limit"}}',
            status: 429,
          ),
        ),
      );

      final response = await port.complete(_olaRequest);

      expect(response.isSuccess, isFalse);
      expect(response.error, isNotNull);
      expect(response.error!.code, 'provider_error');
      expect(response.error!.retryable, isTrue);
      expect(response.content, isEmpty);
      expect(response.error!.message, isNot(contains('Exception')));
      expect(response.error!.message, isNot(contains('stack')));
    });

    test('9. timeout → erro estruturado retryable', () async {
      final slow = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return _json(_olharResponse);
      });
      final port = _provider(
        client: slow,
        timeout: const Duration(milliseconds: 5),
      );

      final response = await port.complete(_olaRequest);

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'timeout');
      expect(response.error?.retryable, isTrue);
    });

    test('10. resposta inválida → erro estruturado', () async {
      final malformed = _provider(
        client: MockClient((_) async => _json('not-json{')),
      );
      final malformedResponse = await malformed.complete(_olaRequest);
      expect(malformedResponse.isSuccess, isFalse);
      expect(malformedResponse.error?.code, 'invalid_response');

      final emptyContent = _provider(
        client: MockClient(
          (_) async => _json(
            '{"id":"x","model":"deepseek-chat","content":"","finishReason":"stop"}',
          ),
        ),
      );
      final emptyResponse = await emptyContent.complete(_olaRequest);
      expect(emptyResponse.isSuccess, isFalse);
      expect(emptyResponse.error?.code, 'invalid_response');
    });

    test('11. ausência de credencial → sem rede + erro estruturado', () async {
      var networkCalls = 0;
      final port = _provider(
        client: MockClient((_) async {
          networkCalls++;
          return _json(_olharResponse);
        }),
        secrets: const _NullSecretProvider(),
      );

      final response = await port.complete(_olaRequest);

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'missing_credential');
      expect(response.error?.retryable, isFalse);
      expect(networkCalls, 0);
    });

    test('12. ausência de endpoint → sem rede + erro estruturado', () async {
      var networkCalls = 0;
      final port = _provider(
        endpoint: '',
        client: MockClient((_) async {
          networkCalls++;
          return _json(_olharResponse);
        }),
      );

      final response = await port.complete(_olaRequest);

      expect(response.isSuccess, isFalse);
      expect(response.error?.code, 'missing_endpoint');
      expect(response.error?.retryable, isFalse);
      expect(networkCalls, 0);
    });

    test('13. segredo nunca é retornado nem exposto', () async {
      const token = 'test-token-xyz';
      final port = _provider(secrets: const _FakeSecretProvider(token: token));

      final ok = await port.complete(_olaRequest);
      expect(jsonEncode(ok.toDeterministicMap()), isNot(contains(token)));

      final failing = _provider(
        secrets: const _FakeSecretProvider(token: token),
        client: MockClient(
          (_) async =>
              _json('{"error":{"code":"x","message":"nope"}}', status: 502),
        ),
      );
      final failed = await failing.complete(_olaRequest);
      expect(failed.error!.message, isNot(contains(token)));
      expect(failed.error!.details.toString(), isNot(contains(token)));
      expect(jsonEncode(failed.toDeterministicMap()), isNot(contains(token)));

      final observer = CollectingAssistantModelProviderObserver();
      final observed = _provider(
        secrets: const _FakeSecretProvider(token: token),
        observer: observer,
      );
      await observed.complete(_olaRequest);
      for (final record in observer.records) {
        expect(jsonEncode(record.toDeterministicMap()), isNot(contains(token)));
      }
    });

    test(
      '14. nenhum dado do ERP é enviado — payload só com as mensagens',
      () async {
        late Map<String, dynamic> capturedBody;
        final port = _provider(
          client: MockClient((request) async {
            capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
            return _json(_olharResponse);
          }),
        );

        await port.complete(
          const AssistantModelRequest(
            messages: [
              AssistantModelMessage(
                role: AssistantModelRole.system,
                content: 'Você é o assistente de eventos.',
              ),
              AssistantModelMessage(
                role: AssistantModelRole.user,
                content: 'Olá',
              ),
            ],
          ),
        );

        expect(capturedBody.keys, isNot(contains('clients')));
        expect(capturedBody.keys, isNot(contains('quotes')));
        expect(capturedBody.keys, isNot(contains('contracts')));
        expect(capturedBody.keys, isNot(contains('agenda')));
        expect(capturedBody.keys, isNot(contains('db')));
        expect(capturedBody.keys, isNot(contains('erp')));
        final messages = capturedBody['messages'] as List;
        expect(messages, hasLength(2));
        for (final message in messages.cast<Map>()) {
          expect(message.keys, containsAll(['role', 'content']));
          expect(message['content'], isA<String>());
        }
        expect(jsonEncode(capturedBody), isNot(contains('CPF')));
        expect(jsonEncode(capturedBody), isNot(contains('CNPJ')));
      },
    );

    test(
      '15. pipeline visual MASTER inalterado: default continua mock local',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final registry = container.read(assistantModelRegistryProvider);
        final providers = registry.listProviders();

        expect(providers, hasLength(1));
        expect(providers.single.id, LocalMockProvider.defaultProviderId);
        expect(
          registry.findProvider('deepseek'),
          isNull,
          reason: 'o DeepSeek não pode ser o provider ativo do PLAY',
        );

        final selected = const LocalAssistantProviderSelector().select(
          registry: registry,
          criteria: const AssistantProviderSelectionCriteria(
            requiredCapabilities: {AssistantModelCapability.text},
          ),
        );
        expect(selected?.provider.id, LocalMockProvider.defaultProviderId);
      },
    );
  });
}
