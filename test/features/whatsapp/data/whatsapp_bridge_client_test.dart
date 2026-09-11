import 'dart:convert';

import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

WhatsAppBridgeClient _client(
  MockClient mock, {
  String endpoint = 'https://supabase.example/functions/v1/whatsapp-bridge',
  String apiKey = 'bridge-key',
}) {
  return WhatsAppBridgeClient(http: mock, endpoint: endpoint, apiKey: apiKey);
}

void main() {
  group('WhatsAppBridgeClient', () {
    test('isConfigured é false sem endpoint ou chave', () {
      expect(
        _client(
          MockClient((_) async => http.Response('{}', 200)),
          endpoint: '',
        ).isConfigured,
        isFalse,
      );
      expect(
        _client(
          MockClient((_) async => http.Response('{}', 200)),
          apiKey: '',
        ).isConfigured,
        isFalse,
      );
    });

    test('fetchInbox parseia a página e envia bearer de aplicativo', () async {
      late http.Request captured;
      final client = _client(
        MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'messages': [
                {
                  'id': 'm1',
                  'wamid': 'wamid-1',
                  'conversationId': 'conv-1',
                  'from': '5511999998888',
                  'messageType': 'text',
                  'content': 'Olá',
                  'timestamp': 1756332000,
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final page = await client.fetchInbox(limit: 10);

      expect(captured.url.path, '/functions/v1/whatsapp-bridge/inbox');
      expect(captured.headers['Authorization'], 'Bearer bridge-key');
      expect(page.messages, hasLength(1));
      final message = page.messages.single;
      expect(message.wamid, 'wamid-1');
      expect(message.from, '5511999998888');
      expect(message.content, 'Olá');
    });

    test('sendReply envia to/text e trata sent=false com errorCode', () async {
      late http.Request captured;
      final client = _client(
        MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'sent': false,
              'error': {'code': 'rate_limited'},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await client.sendReply(to: '5511999998888', text: 'Olá!');

      expect(captured.method, 'POST');
      expect(captured.url.path, '/functions/v1/whatsapp-bridge/reply');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['to'], '5511999998888');
      expect(body['text'], 'Olá!');
      expect(result.sent, isFalse);
      expect(result.errorCode, 'rate_limited');
    });

    test('sendReply com sent=true retorna sucesso', () async {
      final client = _client(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'sent': true}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      final result = await client.sendReply(to: '5511999998888', text: 'Olá!');

      expect(result.sent, isTrue);
      expect(result.errorCode, isNull);
    });

    test('markProcessed envia os ids de mensagem', () async {
      late http.Request captured;
      final client = _client(
        MockClient((request) async {
          captured = request;
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      await client.markProcessed(['m1', 'm2']);

      expect(captured.method, 'POST');
      expect(captured.url.path, '/functions/v1/whatsapp-bridge/processed');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['messageIds'], ['m1', 'm2']);
    });

    test('markProcessed com lista vazia não faz requisição', () async {
      var calls = 0;
      final client = _client(
        MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );

      await client.markProcessed([]);

      expect(calls, 0);
    });

    group('mapeamento de erros HTTP', () {
      test('401/403 → unauthorized', () async {
        final client = _client(
          MockClient((_) async => http.Response('{}', 401)),
        );

        await expectLater(
          client.fetchInbox(),
          throwsA(
            isA<WhatsAppBridgeException>().having(
              (e) => e.failure,
              'failure',
              WhatsAppBridgeFailure.unauthorized,
            ),
          ),
        );
      });

      test('429 → rateLimited', () async {
        final client = _client(
          MockClient((_) async => http.Response('{}', 429)),
        );

        await expectLater(
          client.sendReply(to: '5511999998888', text: 'oi'),
          throwsA(
            isA<WhatsAppBridgeException>().having(
              (e) => e.failure,
              'failure',
              WhatsAppBridgeFailure.rateLimited,
            ),
          ),
        );
      });

      test('503 → notConfigured (fail closed)', () async {
        final client = _client(
          MockClient((_) async => http.Response('{}', 503)),
        );

        await expectLater(
          client.fetchInbox(),
          throwsA(
            isA<WhatsAppBridgeException>().having(
              (e) => e.failure,
              'failure',
              WhatsAppBridgeFailure.notConfigured,
            ),
          ),
        );
      });

      test('500 → provider', () async {
        final client = _client(
          MockClient((_) async => http.Response('{}', 500)),
        );

        await expectLater(
          client.fetchInbox(),
          throwsA(
            isA<WhatsAppBridgeException>().having(
              (e) => e.failure,
              'failure',
              WhatsAppBridgeFailure.provider,
            ),
          ),
        );
      });
    });

    test('timeout → unavailable', () async {
      final client = WhatsAppBridgeClient(
        http: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
        endpoint: 'https://supabase.example/functions/v1/whatsapp-bridge',
        apiKey: 'bridge-key',
        requestTimeout: const Duration(milliseconds: 20),
      );

      await expectLater(
        client.fetchInbox(),
        throwsA(
          isA<WhatsAppBridgeException>().having(
            (e) => e.failure,
            'failure',
            WhatsAppBridgeFailure.unavailable,
          ),
        ),
      );
    });

    test('resposta JSON malformada → unknown', () async {
      final client = _client(
        MockClient((_) async => http.Response('not-json', 200)),
      );

      await expectLater(
        client.fetchInbox(),
        throwsA(
          isA<WhatsAppBridgeException>().having(
            (e) => e.failure,
            'failure',
            WhatsAppBridgeFailure.unknown,
          ),
        ),
      );
    });
  });
}
