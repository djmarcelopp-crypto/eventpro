import 'dart:convert';
import 'dart:io';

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

  group('FASE 4D — diagnóstico da fronteira (por que não houve tool call)', () {
    DeepSeekAgentReasoner reasonerReturning(http.Response response) =>
        DeepSeekAgentReasoner(
          client: MockClient((_) async => response),
          secretProvider: _FakeSecretProvider(
            const AssistantModelCredential(token: 't'),
          ),
          endpointUrl: _endpoint,
        );

    test('erro HTTP preserva o código do backend, não só "provider_error"',
        () async {
      final response = await reasonerReturning(
        http.Response(
          jsonEncode({
            'error': {
              'code': 'unauthorized',
              'message': 'Unauthorized.',
            },
          }),
          401,
        ),
      ).complete(_request());

      expect(response.isFailure, isTrue);
      // O código real é o que diz se o problema é credencial, bearer ou modelo.
      expect(response.error!.code, 'unauthorized');
      expect(response.error!.retryable, isFalse);
      expect(response.error!.details, contains('status:401'));
      expect(response.diagnostics, contains('http:401'));
      expect(response.diagnostics, contains('backendCode:unauthorized'));
    });

    test('backend sem o campo toolCalls denuncia canal de tools quebrado',
        () async {
      // Esta é a assinatura de um proxy ANTIGO: ele responde 200, devolve texto
      // e simplesmente não tem o campo. Sem esse diagnóstico, o resultado é
      // indistinguível de "o modelo decidiu responder em prosa" — e o cérebro
      // vira chatbox sem ninguém perceber.
      final response = await reasonerReturning(
        http.Response(
          jsonEncode({'content': 'Claro, qual evento?', 'finishReason': 'stop'}),
          200,
        ),
      ).complete(_request());

      expect(response.isFailure, isFalse);
      expect(response.toolCalls, isEmpty);
      expect(response.diagnostics, contains('toolChannel:ABSENT'));
    });

    test('backend com o campo vazio diz que a decisão foi do modelo', () async {
      final response = await reasonerReturning(
        http.Response(
          jsonEncode({
            'content': 'Claro, qual evento?',
            'finishReason': 'stop',
            'toolCalls': <Object>[],
          }),
          200,
        ),
      ).complete(_request());

      expect(response.toolCalls, isEmpty);
      expect(response.diagnostics, contains('toolChannel:present'));
      expect(response.diagnostics, contains('toolCalls:0'));
      expect(response.diagnostics, contains('finish:stop'));
    });

    test('tool call devolvido é contado no diagnóstico', () async {
      final response = await reasonerReturning(
        http.Response(
          jsonEncode({
            'content': '',
            'finishReason': 'tool_calls',
            'toolCalls': [
              {
                'id': 'c1',
                'type': 'function',
                'function': {'name': 'search_quotes', 'arguments': '{}'},
              },
            ],
          }),
          200,
        ),
      ).complete(_request());

      expect(response.hasToolCalls, isTrue);
      expect(response.diagnostics, contains('toolChannel:present'));
      expect(response.diagnostics, contains('toolCalls:1'));
      expect(response.diagnostics, contains('finish:tool_calls'));
    });

    test('o turno com ferramentas tem folga de tempo maior que o texto puro',
        () {
      // Um request com dezenas de schemas é mais lento que uma pergunta de
      // texto. O timeout do turno com ferramentas não pode ser o mesmo do
      // caminho legado: cortar em silêncio é indistinguível de "não escolheu
      // ferramenta" — e foi assim que o chatbox reapareceu.
      expect(
        DeepSeekAgentReasoner.defaultTimeout,
        greaterThanOrEqualTo(const Duration(seconds: 60)),
      );
    });
  });

  group('FASE 4D — falha de transporte é nomeada, não lumped', () {
    DeepSeekAgentReasoner reasonerThrowing(Object error) =>
        DeepSeekAgentReasoner(
          client: MockClient((_) async => throw error),
          secretProvider: _FakeSecretProvider(
            const AssistantModelCredential(token: 't'),
          ),
          endpointUrl: _endpoint,
        );

    test('host que não existe vira provider_dns_failure com host e osError',
        () async {
      // Assinatura de um projeto removido/pausado no provedor: o NOME não
      // resolve. Era isto que chegava como um genérico "indisponível".
      final response = await reasonerThrowing(
        const SocketException(
          'Failed host lookup: example-project.supabase.co',
          osError: OSError('nodename nor servname provided, or not known', 8),
        ),
      ).complete(_request());

      expect(response.isFailure, isTrue);
      expect(response.error!.code, 'provider_dns_failure');
      expect(response.diagnostics, contains('transport:dns'));
      expect(response.diagnostics, contains('host:project.supabase.co'));
      expect(
        response.diagnostics.any((d) => d.contains('Failed host lookup')),
        isTrue,
        reason: 'a mensagem original precisa sobreviver',
      );
      expect(
        response.diagnostics.any((d) => d.contains('osError:8')),
        isTrue,
      );
      // O diagnóstico também viaja nas details, para quem lê só o erro.
      expect(response.error!.details, contains('transport:dns'));
    });

    test('conexão recusada é diferente de DNS', () async {
      final response = await reasonerThrowing(
        const SocketException('Connection refused', port: 443),
      ).complete(_request());

      expect(response.error!.code, 'provider_connect_failure');
      expect(response.diagnostics, contains('transport:connect'));
      expect(response.diagnostics, contains('port:443'));
    });

    test('TLS recusado é diferente de conexão', () async {
      final response = await reasonerThrowing(
        const HandshakeException('CERTIFICATE_VERIFY_FAILED'),
      ).complete(_request());

      expect(response.error!.code, 'provider_tls_failure');
      expect(response.diagnostics, contains('transport:tls'));
    });

    test('erro de socket embrulhado pelo http (forma real) mantém a causa',
        () async {
      // `package:http` não deixa o SocketException sair cru: ele lança um
      // ClientException que *implementa* SocketException. A classificação tem
      // que continuar enxergando o DNS através do embrulho.
      final response = await reasonerThrowing(
        _WrappedSocketException(
          const SocketException(
            'Failed host lookup: example-project.supabase.co',
          ),
        ),
      ).complete(_request());

      expect(response.error!.code, 'provider_dns_failure');
      expect(response.diagnostics, contains('transport:dns'));
    });

    test('queda de conexão genérica continua provider_unavailable, mas nomeada',
        () async {
      final response = await reasonerThrowing(
        http.ClientException('Connection closed before full header was received'),
      ).complete(_request());

      expect(response.error!.code, 'provider_unavailable');
      expect(response.diagnostics, contains('transport:client'));
      expect(
        response.diagnostics.any((d) => d.contains('Connection closed')),
        isTrue,
      );
    });

    test('timeout preserva o limite excedido e o host', () async {
      final response = await DeepSeekAgentReasoner(
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(seconds: 2));
          return http.Response('{}', 200);
        }),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: _endpoint,
        timeout: const Duration(milliseconds: 50),
      ).complete(_request());

      expect(response.error!.code, 'timeout');
      expect(response.diagnostics, contains('transport:timeout'));
      expect(response.diagnostics, contains('host:project.supabase.co'));
    });

    test('endpoint malformado é configuração, não indisponibilidade', () async {
      final response = await DeepSeekAgentReasoner(
        client: MockClient((_) async => http.Response('{}', 200)),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: 'nao-e-uma-url',
      ).complete(_request());

      expect(response.error!.code, 'invalid_endpoint');
      expect(response.diagnostics, contains('endpoint:invalid'));
    });

    test('nenhum token vaza para o diagnóstico', () async {
      final response = await DeepSeekAgentReasoner(
        client: MockClient((request) async {
          // O header existe na requisição e NÃO pode aparecer no diagnóstico.
          expect(request.headers['Authorization'], 'Bearer t');
          throw http.ClientException(
            'falha ao enviar Bearer ${'x' * 64}',
          );
        }),
        secretProvider: _FakeSecretProvider(
          const AssistantModelCredential(token: 't'),
        ),
        endpointUrl: _endpoint,
      ).complete(_request());

      final joined = response.diagnostics.join(' ');
      expect(joined.contains('x' * 40), isFalse);
      expect(joined, contains('<removido>'));
    });
  });
}

/// Reproduz `_ClientSocketException` do `package:http`: um `ClientException` que
/// também é `SocketException`. É a forma com que um erro de DNS realmente chega.
class _WrappedSocketException extends http.ClientException
    implements SocketException {
  _WrappedSocketException(this.cause)
    : super(cause.message, Uri.parse('https://project.supabase.co/fn'));

  final SocketException cause;

  @override
  InternetAddress? get address => cause.address;

  @override
  OSError? get osError => cause.osError;

  @override
  int? get port => cause.port;
}
