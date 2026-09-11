import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_exception.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_inbound_message.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_reply_result.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_inbox_service.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_response_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_whatsapp_bridge_client.dart';
import '../fakes/fake_whatsapp_client_resolver.dart';
import '../fakes/fake_whatsapp_interaction_repository.dart';

WhatsAppInboundMessage _message({
  String id = 'm1',
  String wamid = 'wamid-1',
  String from = '5511999998888',
  String messageType = 'text',
  String? content = 'Olá',
}) {
  return WhatsAppInboundMessage(
    id: id,
    wamid: wamid,
    conversationId: 'conv-1',
    from: from,
    messageType: messageType,
    content: content,
    timestamp: 1756332000,
  );
}

const _noQuoteResolution = WhatsAppClientResolution(
  kind: WhatsAppClientResolutionKind.identifiedNoQuote,
);

WhatsAppInboxService _service({
  required FakeWhatsAppBridgeClient bridge,
  required FakeWhatsAppClientResolver resolver,
  required FakeWhatsAppInteractionRepository interactions,
}) {
  return WhatsAppInboxService(
    bridge: bridge,
    resolver: resolver,
    responseBuilder: const WhatsAppResponseBuilder(),
    interactions: interactions,
  );
}

void main() {
  group('WhatsAppInboxService', () {
    test(
      'processa mensagem nova: registra, resolve, responde e marca',
      () async {
        final bridge = FakeWhatsAppBridgeClient(inbox: [_message()]);
        final resolver = FakeWhatsAppClientResolver(
          (phone) => _noQuoteResolution,
        );
        final interactions = FakeWhatsAppInteractionRepository();
        final service = _service(
          bridge: bridge,
          resolver: resolver,
          interactions: interactions,
        );

        final result = await service.sync(limit: 20);

        expect(result.fetched, 1);
        expect(result.processed, 1);
        expect(result.replied, 1);
        expect(result.failed, 0);
        expect(result.skippedDuplicates, 0);
        expect(result.succeeded, isTrue);

        expect(resolver.resolveCalls, ['5511999998888']);
        expect(bridge.replyCalls, hasLength(1));
        expect(bridge.replyCalls.single.to, '5511999998888');
        expect(bridge.processedCalls, [
          ['m1'],
        ]);

        final stored = interactions.all.single;
        expect(stored.wamid, 'wamid-1');
        expect(stored.status, WhatsAppInteractionStatus.replied);
        expect(stored.replyContent, isNotNull);
      },
    );

    test('wamid duplicado não é reprocessado nem re-respondido', () async {
      final existing = WhatsAppInteraction(
        id: 'local-1',
        wamid: 'wamid-dup',
        direction: WhatsAppInteractionDirection.inbound,
        contactIdentifier: '5511999998888',
        status: WhatsAppInteractionStatus.replied,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final interactions = FakeWhatsAppInteractionRepository();
      await interactions.upsert(existing);

      final bridge = FakeWhatsAppBridgeClient(
        inbox: [_message(wamid: 'wamid-dup')],
      );
      var resolverCalls = 0;
      final resolver = FakeWhatsAppClientResolver((phone) {
        resolverCalls++;
        return _noQuoteResolution;
      });
      final service = _service(
        bridge: bridge,
        resolver: resolver,
        interactions: interactions,
      );

      final result = await service.sync(limit: 20);

      expect(result.skippedDuplicates, 1);
      expect(result.processed, 0);
      expect(result.replied, 0);
      expect(resolverCalls, 0);
      expect(bridge.replyCalls, isEmpty);
      expect(bridge.processedCalls, isEmpty);
      expect(interactions.all, hasLength(1)); // nenhuma nova linha
    });

    test(
      'falha de envio registra status failed e não conta como enviada',
      () async {
        final bridge = FakeWhatsAppBridgeClient(
          inbox: [_message()],
          replyResult: const WhatsAppReplyResult(
            sent: false,
            errorCode: 'provider_error',
          ),
        );
        final resolver = FakeWhatsAppClientResolver(
          (phone) => _noQuoteResolution,
        );
        final interactions = FakeWhatsAppInteractionRepository();
        final service = _service(
          bridge: bridge,
          resolver: resolver,
          interactions: interactions,
        );

        final result = await service.sync(limit: 20);

        expect(result.failed, 1);
        expect(result.replied, 0);

        final stored = interactions.all.single;
        expect(stored.status, WhatsAppInteractionStatus.failed);
        expect(stored.errorCode, 'provider_error');
        expect(stored.replyContent, isNull);
      },
    );

    test('exceção do bridge no envio registra failed com o código', () async {
      final bridge = FakeWhatsAppBridgeClient(
        inbox: [_message()],
        replyError: const WhatsAppBridgeException(
          WhatsAppBridgeFailure.rateLimited,
        ),
      );
      final resolver = FakeWhatsAppClientResolver(
        (phone) => _noQuoteResolution,
      );
      final interactions = FakeWhatsAppInteractionRepository();
      final service = _service(
        bridge: bridge,
        resolver: resolver,
        interactions: interactions,
      );

      final result = await service.sync(limit: 20);

      expect(result.failed, 1);
      expect(result.replied, 0);

      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.failed);
      expect(stored.errorCode, 'rateLimited');
    });

    test(
      'mensagem sem conteúdo (tipo não suportado) responde pedindo texto',
      () async {
        final bridge = FakeWhatsAppBridgeClient(
          inbox: [_message(messageType: 'audio', content: null)],
        );
        final resolver = FakeWhatsAppClientResolver(
          (phone) => _noQuoteResolution,
        );
        final interactions = FakeWhatsAppInteractionRepository();
        final service = _service(
          bridge: bridge,
          resolver: resolver,
          interactions: interactions,
        );

        final result = await service.sync(limit: 20);

        expect(result.replied, 1);
        expect(bridge.replyCalls.single.text, contains('mensagens de texto'));
      },
    );

    test('falha ao buscar no relé propaga e não registra interação', () async {
      final bridge = FakeWhatsAppBridgeClient(
        fetchError: const WhatsAppBridgeException(
          WhatsAppBridgeFailure.unavailable,
        ),
      );
      final resolver = FakeWhatsAppClientResolver(
        (phone) => _noQuoteResolution,
      );
      final interactions = FakeWhatsAppInteractionRepository();
      final service = _service(
        bridge: bridge,
        resolver: resolver,
        interactions: interactions,
      );

      await expectLater(
        service.sync(limit: 20),
        throwsA(
          isA<WhatsAppBridgeException>().having(
            (e) => e.failure,
            'failure',
            WhatsAppBridgeFailure.unavailable,
          ),
        ),
      );
      expect(interactions.all, isEmpty);
    });
  });
}
