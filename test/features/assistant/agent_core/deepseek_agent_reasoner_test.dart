import 'dart:convert';

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_credential.dart';
import 'package:eventpro/features/assistant/services/agent_core/deepseek_agent_reasoner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeSecretProvider implements AssistantSecretProvider {
  _FakeSecretProvider(this._credential);

  final AssistantModelCredential? _credential;

  @override
  Future<AssistantModelCredential?> resolve() async => _credential;
}

const _endpoint = 'https://project.supabase.co/functions/v1/djproai-model';

AgentReasonerRequest _request({bool withTools = true}) => AgentReasonerRequest(
  messages: [AgentMessage.user('Agenda hoje buscar a Isabella às 11h.')],
  tools: withTools
      ? const [
          AgentTool(
            name: 'create_event',
            description: 'cria um compromisso',
            kind: AgentToolKind.write,
            parameters: {
              'type': 'object',
              'properties': {
                'title': {'type': 'string'},
              },
            },
          ),
        ]
      : const [],
  memory: AgentIntentMemory(),
);

void main() {
  group('DeepSeekAgentReasoner — tool calling nativo (aditivo)', () {
    test('sem endpoint configurado devolve erro tipado', () async {
      final reasoner = DeepSeekAgentReasoner(
        client: MockClient((_) async => http.Response('{}', 200)),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
      );

      final response = await reasoner.complete(_request());

      expect(response.isFailure, isTrue);
      expect(response.error!.code, 'missing_endpoint');
    });

    test('sem credencial devolve missing_credential', () async {
      final reasoner = DeepSeekAgentReasoner(
        client: MockClient((_) async => http.Response('{}', 200)),
        secretProvider: _FakeSecretProvider(null),
        endpointUrl: _endpoint,
      );

      final response = await reasoner.complete(_request());

      expect(response.isFailure, isTrue);
      expect(response.error!.code, 'missing_credential');
    });

    test('envia tools/tool_choice e devolve tool_calls decodificado', () async {
      Map<String, Object?>? sentPayload;
      final reasoner = DeepSeekAgentReasoner(
        client: MockClient((request) async {
          sentPayload = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            jsonEncode({
              'content': '',
              'finishReason': 'tool_calls',
              'toolCalls': [
                {
                  'id': 'call_1',
                  'type': 'function',
                  'function': {
                    'name': 'create_event',
                    'arguments':
                        '{"title":"Buscar Isabella","start":"2026-10-05T11:00:00"}',
                  },
                },
              ],
              'usage': {
                'promptTokens': 12,
                'completionTokens': 8,
                'totalTokens': 20,
              },
            }),
            200,
          );
        }),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: _endpoint,
      );

      final response = await reasoner.complete(_request());

      expect(response.isFailure, isFalse);
      expect(response.finishReason, 'tool_calls');
      expect(response.toolCalls, hasLength(1));
      expect(response.toolCalls.single.name, 'create_event');
      expect(response.toolCalls.single.arguments['title'], 'Buscar Isabella');
      expect(response.usage.totalTokens, 20);

      expect(sentPayload!['tools'], isA<List>());
      expect(sentPayload!['toolChoice'], 'auto');
      final messages = sentPayload!['messages']! as List;
      expect((messages.single as Map)['role'], 'user');
    });

    test('sem tools o payload preserva o contrato de texto anterior', () async {
      Map<String, Object?>? sentPayload;
      final reasoner = DeepSeekAgentReasoner(
        client: MockClient((request) async {
          sentPayload = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            jsonEncode({'content': 'Olá!', 'finishReason': 'stop'}),
            200,
          );
        }),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: _endpoint,
      );

      final response = await reasoner.complete(_request(withTools: false));

      expect(response.content, 'Olá!');
      expect(response.toolCalls, isEmpty);
      expect(sentPayload!.containsKey('tools'), isFalse);
      expect(sentPayload!.containsKey('toolChoice'), isFalse);
    });

    test('erro do provider é reportado como retryable quando 5xx', () async {
      final reasoner = DeepSeekAgentReasoner(
        client: MockClient((_) async => http.Response('boom', 503)),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: _endpoint,
      );

      final response = await reasoner.complete(_request());

      expect(response.isFailure, isTrue);
      expect(response.error!.code, 'provider_error');
      expect(response.error!.retryable, isTrue);
    });

    test('corpo inválido vira invalid_response', () async {
      final reasoner = DeepSeekAgentReasoner(
        client: MockClient((_) async => http.Response('não é json', 200)),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: _endpoint,
      );

      final response = await reasoner.complete(_request());

      expect(response.isFailure, isTrue);
      expect(response.error!.code, 'invalid_response');
    });
  });
}
