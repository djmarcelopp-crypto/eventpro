import 'dart:convert';

import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// D1 — Contrato real app ↔ bridge.
//
// O teste vizinho (`whatsapp_bridge_client_test.dart`) alimenta o cliente com
// JSON **escrito à mão**. Isso prova que o parser funciona contra o que o autor
// imaginou que o bridge devolve — não contra o que o bridge realmente devolve.
// Se o handler mudasse o nome de um campo, aquele teste continuaria verde e a
// quebra só apareceria em produção, com o cliente lendo `null`.
//
// Este arquivo fecha essa lacuna: as duas respostas abaixo foram **capturadas
// literalmente** de uma execução real do handler `whatsapp-bridge` sobre socket
// HTTP, com store em memória e credenciais isoladas de teste. Nenhuma linha foi
// editada à mão — a string é a resposta do servidor, byte a byte.
//
// Como reproduzir a captura: subir `handleRequest` com um store em memória,
// entregar o webhook assinado por HMAC, e ler `GET /inbox` com o bearer. O
// processo está descrito em `docs/tasks/D1-WHATSAPP-BRIDGE.md` (§15).

/// Resposta real de `POST /` (webhook assinado aceito).
const String _realWebhookAckBody = '{"ok":true,"accepted":1}';

/// Resposta real de `GET /inbox?limit=20` após o webhook acima.
const String _realInboxBody =
    '{"messages":[{"id":"65e6e603-91ce-4b33-9905-f229cf8ed722",'
    '"wamid":"wamid.FIXTURE.1","conversationId":"conv-1",'
    '"from":"5511999998888","messageType":"text",'
    '"content":"Olá, bom dia!","timestamp":1724800000}],"count":1}';

/// Resposta real de `POST /reply` (a Meta aceitou o envio).
const String _realReplyBody = '{"ok":true,"sent":true}';

WhatsAppBridgeClient _client(MockClient mock) {
  return WhatsAppBridgeClient(
    http: mock,
    endpoint: 'https://supabase.example/functions/v1/whatsapp-bridge',
    apiKey: 'bridge-key',
  );
}

void main() {
  group('D1 — contrato real app ↔ bridge (saída capturada do servidor)', () {
    test('fetchInbox lê a resposta REAL do bridge sem perder campo', () async {
      final client = _client(
        MockClient(
          (_) async => http.Response(
            _realInboxBody,
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      final page = await client.fetchInbox(limit: 20);

      expect(page.count, 1);
      expect(page.messages, hasLength(1));

      final message = page.messages.single;
      expect(message.id, '65e6e603-91ce-4b33-9905-f229cf8ed722');
      expect(message.wamid, 'wamid.FIXTURE.1');
      expect(message.conversationId, 'conv-1');
      expect(message.messageType, 'text');
      expect(message.content, 'Olá, bom dia!');
      expect(message.timestamp, 1724800000);
    });

    test(
      'o número chega completo, porque é ele que permite responder',
      () async {
        final client = _client(
          MockClient(
            (_) async => http.Response(
              _realInboxBody,
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
        );

        final message = (await client.fetchInbox()).messages.single;

        // O bridge entrega o wa_id verbatim (só os LOGS são mascarados). Isso é
        // deliberado: o `from` é o destinatário usado no `/reply`. Mascarar aqui
        // quebraria a resposta. Este teste existe para que uma "melhoria" de
        // privacidade no inbox não passe silenciosamente quebrando o envio.
        expect(message.from, '5511999998888');
        expect(message.from, matches(RegExp(r'^\d{8,15}$')));
      },
    );

    test('sendReply lê a resposta REAL de sucesso', () async {
      late http.Request captured;
      final client = _client(
        MockClient((request) async {
          captured = request;
          return http.Response(
            _realReplyBody,
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await client.sendReply(
        to: '5511999998888',
        text: 'Olá! Tudo bem?',
      );

      expect(result.sent, isTrue);
      expect(result.errorCode, isNull);

      // O corpo enviado precisa ser exatamente o que o handler valida.
      final sentBody = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(sentBody['to'], '5511999998888');
      expect(sentBody['text'], 'Olá! Tudo bem?');
      expect(captured.headers['Authorization'], 'Bearer bridge-key');
    });

    test('o ack real do webhook não é confundido com página de inbox', () {
      // O bridge responde `{"ok":true,"accepted":1}` ao webhook — sem a lista
      // `messages`. O cliente deve recusar isso como página, e não devolver uma
      // página vazia que faria o app achar que "não há mensagens".
      final client = _client(
        MockClient(
          (_) async => http.Response(
            _realWebhookAckBody,
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(client.fetchInbox(), throwsA(isA<Exception>()));
    });
  });
}
