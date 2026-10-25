// D1.4 — Laço vivo do OPPER PRO: webhook → Drift → aprovação → envio.
//
// Este teste NÃO usa fakes no caminho crítico: fala HTTP com o bridge real
// (`tool/whatsapp_test/server.mjs`) usando o mesmo `WhatsAppBridgeClient` do
// app, grava no banco Drift real (arquivo temporário) e passa pelo mesmo
// `WhatsAppInboxService` que a tela WhatsApp usa.
//
// O único passo substituído é a Graph API da Meta: o bridge sobe com
// TEST_BRIDGE_DRY_REPLY=1, então o envio é registrado e NÃO sai para a Meta.
// É isso que permite validar "aprovação manual → envio" sem mensagem real.
//
// Fica fora de `test/` de propósito: depende de um bridge rodando na máquina,
// portanto não pode entrar no CI. Execução (com o bridge no ar em 8787):
//
//   WHATSAPP_TEST_BRIDGE=http://127.0.0.1:8787 \
//   WHATSAPP_TEST_BRIDGE_KEY=<chave> \
//   WHATSAPP_TEST_APP_SECRET=<app secret do ambiente de teste> \
//   flutter test tool/whatsapp_test/app_loop_test.dart
//
// Sem essas variáveis o teste é pulado, nunca falha por ambiente.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/whatsapp/data/repositories/drift_whatsapp_interaction_repository.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_approval_result.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_reply_policy.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_client_resolver.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_inbox_service.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_response_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Resolvedor controlado: o harness não tem base de clientes, então fixa
/// "contato sem orçamento" — o caminho que gera rascunho em vez de silêncio.
class _StubResolver implements WhatsAppClientResolver {
  @override
  Future<WhatsAppClientResolution> resolve({required String phone}) async {
    return const WhatsAppClientResolution(
      kind: WhatsAppClientResolutionKind.identifiedNoQuote,
    );
  }
}

final _endpoint = Platform.environment['WHATSAPP_TEST_BRIDGE'];
final _bridgeKey = Platform.environment['WHATSAPP_TEST_BRIDGE_KEY'];
final _appSecret = Platform.environment['WHATSAPP_TEST_APP_SECRET'];

void main() {
  final configured = _endpoint != null && _bridgeKey != null && _appSecret != null;

  group('D1.4 — laço vivo (bridge real + Drift real + aprovação manual)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftWhatsAppInteractionRepository repository;
    late WhatsAppBridgeClient bridge;
    late WhatsAppInboxService service;

    const recipient = '5551999998888';
    // wamid único por execução: reexecutar não pode colidir com o estado
    // anterior do bridge e mascarar um falso positivo.
    final wamid = 'wamid.APP-LOOP-${DateTime.now().microsecondsSinceEpoch}';

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('wa_app_loop_');
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftWhatsAppInteractionRepository(database);
      bridge = WhatsAppBridgeClient(
        http: http.Client(),
        endpoint: _endpoint!,
        apiKey: _bridgeKey!,
      );
      service = WhatsAppInboxService(
        bridge: bridge,
        resolver: _StubResolver(),
        responseBuilder: const WhatsAppResponseBuilder(),
        interactions: repository,
      );
    });

    tearDownAll(() async {
      await database.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    /// Entrega um webhook assinado exatamente como a Meta faz.
    Future<void> deliverFromMeta(String text) async {
      final body = jsonEncode({
        'object': 'whatsapp_business_account',
        'entry': [
          {
            'id': 'test-waba',
            'changes': [
              {
                'field': 'messages',
                'value': {
                  'messaging_product': 'whatsapp',
                  'metadata': {'phone_number_id': '111222333444555'},
                  'contacts': [
                    {
                      'profile': {'name': 'Destinatário Teste'},
                      'wa_id': recipient,
                    },
                  ],
                  'messages': [
                    {
                      'from': recipient,
                      'id': wamid,
                      'timestamp':
                          '${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
                      'type': 'text',
                      'text': {'body': text},
                    },
                  ],
                },
              },
            ],
          },
        ],
      });
      final signature = Hmac(sha256, utf8.encode(_appSecret!))
          .convert(utf8.encode(body))
          .toString();
      final response = await http.post(
        Uri.parse('$_endpoint/'),
        headers: {
          'content-type': 'application/json',
          'x-hub-signature-256': 'sha256=$signature',
        },
        body: body,
      );
      expect(response.statusCode, 200, reason: 'webhook recusado pelo bridge');
    }

    test('1. webhook da Meta é aceito pelo bridge', () async {
      await deliverFromMeta('Olá, preciso de informações');
    }, skip: configured ? false : 'sem bridge configurado');

    test('2. sync traz a mensagem para o banco local (Drift)', () async {
      final result = await service.sync(policy: WhatsAppReplyPolicy.manualApproval);

      expect(result.fetched, greaterThanOrEqualTo(1));
      final stored = await repository.findByWamid(wamid);
      expect(stored, isNotNull, reason: 'mensagem não foi persistida');
      expect(stored!.contactIdentifier, recipient);
      expect(stored.status, WhatsAppInteractionStatus.awaitingApproval);
      expect(stored.replyContent, isNotNull);
      expect(stored.replyContent, isNotEmpty,
          reason: 'rascunho não foi preparado');
    }, skip: configured ? false : 'sem bridge configurado');

    test('3. nada foi enviado antes da aprovação', () async {
      final stored = await repository.findByWamid(wamid);
      expect(stored!.sentAt, isNull, reason: 'enviou sem aprovação manual');
    }, skip: configured ? false : 'sem bridge configurado');

    test('4. deduplicação: reentrega do mesmo wamid não duplica', () async {
      final before = (await repository.listAll()).length;

      // A Meta redelivra o mesmo evento. O bridge já marcou como processada,
      // então o segundo sync não deve encontrar nada — e se encontrasse, a
      // barreira local (`existsWamid`) ainda impediria a duplicata.
      await deliverFromMeta('Olá, preciso de informações');
      final result =
          await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final after = (await repository.listAll()).length;

      expect(after, before, reason: 'duplicou a interação local');
      expect(result.processed, 0, reason: 'reprocessou um wamid já tratado');
    }, skip: configured ? false : 'sem bridge configurado');

    test('5. aprovação manual envia pelo bridge e marca como respondida',
        () async {
      final stored = await repository.findByWamid(wamid);
      final result = await service.approve(stored!.id);

      expect(result.outcome, WhatsAppApprovalOutcome.sent,
          reason: 'falha: ${result.errorCode}');

      final after = await repository.findById(stored.id);
      expect(after!.status, WhatsAppInteractionStatus.replied);
      expect(after.sentAt, isNotNull);
    }, skip: configured ? false : 'sem bridge configurado');

    test('6. persistência sobrevive ao fechamento do banco', () async {
      await database.close();
      final reopened = AppDatabase.forTesting(dbFile);
      final reloaded = DriftWhatsAppInteractionRepository(reopened);
      final stored = await reloaded.findByWamid(wamid);

      expect(stored, isNotNull, reason: 'registro perdido no reopen');
      expect(stored!.status, WhatsAppInteractionStatus.replied);

      database = reopened;
    }, skip: configured ? false : 'sem bridge configurado');
  });
}
