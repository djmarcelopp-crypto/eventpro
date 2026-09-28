import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:eventpro/app/providers/ai_model_provider_provider.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_credential.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_role.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';

// C5.4 — deterministic tests for the runtime endpoint wiring of the DeepSeek
// adapter. They never touch the network (MockClient) and never embed a secret:
// the "endpoint configured" property is proven by the pass-through contract,
// the `missing_endpoint` fail-closed path, and the absence of any key in the
// payload/errors/logs.

const _okBody =
    '{"id":"resp-1","model":"deepseek-chat","content":"Olá! Boa noite! Como posso ajudar?","finishReason":"stop","usage":{"promptTokens":12,"completionTokens":9,"totalTokens":21}}';

const _request = AssistantModelRequest(
  messages: [
    AssistantModelMessage(
      role: AssistantModelRole.user,
      content: 'Olá, boa noite',
    ),
  ],
);

class _FakeSecretProvider implements AssistantSecretProvider {
  const _FakeSecretProvider(this.token);

  final String token;

  @override
  Future<AssistantModelCredential?> resolve() async {
    return AssistantModelCredential(token: token, source: 'test');
  }
}

const _secretToken = 'tok-RUNTIME-SECRET-7f3a9c21';

void main() {
  group('C5.4 — deepSeekModelProvider runtime wiring', () {
    test(
      '1. endpoint configurado → provider único recebe o endpoint correto',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final provider = container.read(deepSeekModelProvider);
        final again = container.read(deepSeekModelProvider);

        // Provider real único (sem mock/registry), Riverpod cache preserva a
        // mesma instância na composição.
        expect(provider, isA<DeepSeekAssistantModelProvider>());
        expect(identical(provider, again), isTrue);

        // O endpoint é repassado direto da configuração de runtime
        // `DJPROAI_ENDPOINT` — mesmo valor que o provider carregou.
        final deepSeek = provider as DeepSeekAssistantModelProvider;
        expect(
          deepSeek.endpointUrl,
          const String.fromEnvironment('DJPROAI_ENDPOINT'),
        );
      },
    );

    test(
      '2. endpoint ausente → erro estruturado `missing_endpoint` sem rede',
      () async {
        var networkCalls = 0;
        final provider = DeepSeekAssistantModelProvider(
          client: MockClient((_) async {
            networkCalls++;
            return http.Response(_okBody, 200);
          }),
          secretProvider: const _FakeSecretProvider(_secretToken),
          endpointUrl: '',
        );

        final response = await provider.complete(_request);

        expect(response.isSuccess, isFalse);
        expect(response.error, isNotNull);
        expect(response.error!.code, 'missing_endpoint');
        expect(response.error!.retryable, isFalse);
        expect(response.error!.message, contains('não está configurado'));
        expect(networkCalls, 0, reason: 'nada chega à rede sem endpoint');

        final health = await provider.health();
        expect(health.isHealthy, isFalse);
        expect(health.status, AssistantModelProviderHealthStatus.degraded);
      },
    );

    test('3. endpoint configurado → payload chega ao endpoint correto e nunca '
        'carrega API key/secret no corpo', () async {
      const endpoint = 'https://backend.test/v1/djproai-model';
      late Uri capturedUri;
      late Map<String, dynamic> capturedBody;
      final provider = DeepSeekAssistantModelProvider(
        client: MockClient((request) async {
          capturedUri = request.url;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(_okBody, 200);
        }),
        secretProvider: const _FakeSecretProvider(_secretToken),
        endpointUrl: endpoint,
      );

      const request = AssistantModelRequest(
        messages: [
          AssistantModelMessage(
            role: AssistantModelRole.user,
            content: 'Olá, boa noite',
          ),
        ],
        modelId: 'deepseek-chat',
      );

      final response = await provider.complete(request);

      expect(response.isSuccess, isTrue);
      expect(capturedUri.toString(), endpoint);

      final body = jsonEncode(capturedBody);
      for (final term in [
        'apiKey',
        'api_key',
        'secret',
        'DJPROAI_SECRET',
        _secretToken,
        'sk-',
      ]) {
        expect(
          body,
          isNot(contains(term)),
          reason: 'nenhuma chave pode vazar no payload do Flutter',
        );
      }
      expect(
        capturedBody.keys,
        containsAll(['messages', 'model', 'jsonMode', 'stream']),
      );
    });

    test('4. endpoint configurado → header Authorization carrega só o bearer '
        'delegado (nunca a DEEPSEEK_API_KEY)', () async {
      late String capturedAuth;
      final provider = DeepSeekAssistantModelProvider(
        client: MockClient((request) async {
          capturedAuth = request.headers['Authorization'] ?? '';
          return http.Response(_okBody, 200);
        }),
        secretProvider: const _FakeSecretProvider(_secretToken),
        endpointUrl: 'https://backend.test/v1/djproai-model',
      );

      await provider.complete(_request);

      expect(capturedAuth, 'Bearer $_secretToken');
      expect(capturedAuth, isNot(contains('sk-')));
      expect(capturedAuth, isNot(contains('DEEPSEEK_API_KEY')));
    });

    test('5. nenhum secret aparece em erros, detalhes ou observação', () async {
      final observer = CollectingAssistantModelProviderObserver();
      final provider = DeepSeekAssistantModelProvider(
        client: MockClient(
          (_) async => http.Response(
            '{"error":{"code":"upstream","message":"boom"}}',
            500,
          ),
        ),
        secretProvider: const _FakeSecretProvider(_secretToken),
        endpointUrl: 'https://backend.test/v1/djproai-model',
        observer: observer,
      );

      final response = await provider.complete(_request);

      expect(response.isSuccess, isFalse);
      final error = response.error!;
      final surfaced = [
        error.code,
        error.message,
        ...error.details,
        observer.records.map((r) => r.details.join(' ')).join(' '),
      ].join(' ');
      expect(surfaced, isNot(contains(_secretToken)));
      expect(surfaced, isNot(contains('DJPROAI_SECRET')));
      expect(surfaced, isNot(contains('sk-')));
    });

    test('6. servidor rejeita o bearer (401) → erro estruturado provider_error '
        'sem vazar secret e sem retry cego', () async {
      final provider = DeepSeekAssistantModelProvider(
        client: MockClient(
          (_) async => http.Response(
            '{"error":{"code":"unauthorized","message":"Unauthorized."}}',
            401,
          ),
        ),
        secretProvider: const _FakeSecretProvider(_secretToken),
        endpointUrl: 'https://backend.test/v1/djproai-model',
      );

      final response = await provider.complete(_request);

      expect(response.isSuccess, isFalse);
      expect(response.error, isNotNull);
      expect(response.error!.code, 'provider_error');
      expect(response.error!.retryable, isFalse);
      expect(response.error!.details, contains('status:401'));
      final surfaced = [
        response.error!.code,
        response.error!.message,
        ...response.error!.details,
      ].join(' ');
      expect(surfaced, isNot(contains(_secretToken)));
      expect(surfaced, isNot(contains('DJPROAI_SECRET')));
    });
  });
}
