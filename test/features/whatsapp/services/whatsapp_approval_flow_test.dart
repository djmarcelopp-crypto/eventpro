import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_exception.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_approval_result.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_inbound_message.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_reply_policy.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_reply_result.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_inbox_service.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_response_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_whatsapp_bridge_client.dart';
import '../fakes/fake_whatsapp_client_resolver.dart';
import '../fakes/fake_whatsapp_interaction_repository.dart';

const _noQuoteResolution = WhatsAppClientResolution(
  kind: WhatsAppClientResolutionKind.identifiedNoQuote,
);

WhatsAppInboundMessage _message({
  String id = 'm1',
  String wamid = 'wamid-1',
  String from = '5511999998888',
  String content = 'Olá',
}) {
  return WhatsAppInboundMessage(
    id: id,
    wamid: wamid,
    conversationId: 'conv-1',
    from: from,
    messageType: 'text',
    content: content,
    timestamp: 1756332000,
  );
}

/// Relógio controlável: as regras de janela de 24 h dependem dele.
class _Clock {
  _Clock(this.now);

  DateTime now;

  DateTime call() => now;

  void advance(Duration delta) => now = now.add(delta);
}

void main() {
  group('D1.1 — rascunho e aprovação manual', () {
    late FakeWhatsAppBridgeClient bridge;
    late FakeWhatsAppInteractionRepository interactions;
    late _Clock clock;
    late WhatsAppInboxService service;

    setUp(() {
      bridge = FakeWhatsAppBridgeClient(inbox: [_message()]);
      interactions = FakeWhatsAppInteractionRepository();
      clock = _Clock(DateTime(2026, 10, 25, 9));
      service = WhatsAppInboxService(
        bridge: bridge,
        resolver: FakeWhatsAppClientResolver((_) => _noQuoteResolution),
        responseBuilder: const WhatsAppResponseBuilder(),
        interactions: interactions,
        now: clock.call,
      );
    });

    test('modo manual grava rascunho e não envia nada', () async {
      final result = await service.sync(
        policy: WhatsAppReplyPolicy.manualApproval,
      );

      expect(result.fetched, 1);
      expect(result.drafted, 1);
      expect(result.replied, 0);
      expect(result.failed, 0);
      expect(result.hasPendingApprovals, isTrue);
      expect(result.succeeded, isTrue);

      // Invariante de segurança: nada foi enviado à Meta.
      expect(bridge.replyCalls, isEmpty);
      // Mas o relé foi limpo, para a fila não travar novos ciclos.
      expect(bridge.processedCalls, [
        ['m1'],
      ]);

      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.awaitingApproval);
      expect(stored.isAwaitingApproval, isTrue);
      expect(stored.replyContent, isNotNull);
      expect(stored.sentAt, isNull);
    });

    test('aprovar envia a resposta e marca como replied', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;

      clock.advance(const Duration(minutes: 5));
      final result = await service.approve(draft.id);

      expect(result.outcome, WhatsAppApprovalOutcome.sent);
      expect(bridge.replyCalls, hasLength(1));
      expect(bridge.replyCalls.single.to, '5511999998888');
      expect(bridge.replyCalls.single.text, draft.replyContent);

      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.replied);
      expect(stored.sentAt, isNotNull);
    });

    test('aprovar com texto ajustado envia o texto novo', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;

      final result = await service.approve(
        draft.id,
        text: '  Resposta revisada pelo operador  ',
      );

      expect(result.outcome, WhatsAppApprovalOutcome.sent);
      expect(bridge.replyCalls.single.text, 'Resposta revisada pelo operador');
      expect(interactions.all.single.replyContent, 'Resposta revisada pelo operador');
    });

    test('fora da janela de 24 h recusa sem enviar e preserva o rascunho',
        () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;

      clock.advance(const Duration(hours: 25, minutes: 1));
      final result = await service.approve(draft.id);

      expect(result.outcome, WhatsAppApprovalOutcome.expiredWindow);
      expect(result.errorCode, WhatsAppInboxService.outsideWindowErrorCode);
      expect(bridge.replyCalls, isEmpty);

      // Rascunho continua visível para o operador decidir por template.
      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.awaitingApproval);
      expect(stored.errorCode, 'outside_window');
      expect(stored.replyContent, isNotNull);
    });

    test('falha do provedor no envio marca failed e mantém o texto', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;
      bridge.replyResult = const WhatsAppReplyResult(
        sent: false,
        errorCode: '131047',
      );

      final result = await service.approve(draft.id);

      expect(result.outcome, WhatsAppApprovalOutcome.failed);
      expect(result.errorCode, '131047');
      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.failed);
      expect(stored.replyContent, draft.replyContent);
    });

    test('exceção do bridge no envio marca failed com o nome da falha',
        () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;
      bridge.replyError = const WhatsAppBridgeException(
        WhatsAppBridgeFailure.rateLimited,
      );

      final result = await service.approve(draft.id);

      expect(result.outcome, WhatsAppApprovalOutcome.failed);
      expect(result.errorCode, 'rateLimited');
      expect(interactions.all.single.status, WhatsAppInteractionStatus.failed);
    });

    test('descartar não envia e marca discarded', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;

      final result = await service.discard(draft.id);

      expect(result.outcome, WhatsAppApprovalOutcome.discarded);
      expect(bridge.replyCalls, isEmpty);
      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.discarded);
      expect(stored.processedAt, isNotNull);
    });

    test('editar rascunho troca o texto e mantém pendente', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;

      final result = await service.updateDraft(draft.id, 'Novo texto');

      expect(result.outcome, WhatsAppApprovalOutcome.updated);
      expect(bridge.replyCalls, isEmpty);
      final stored = interactions.all.single;
      expect(stored.status, WhatsAppInteractionStatus.awaitingApproval);
      expect(stored.replyContent, 'Novo texto');
    });

    test('rascunho já resolvido não é reenviado', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;
      await service.approve(draft.id);

      final again = await service.approve(draft.id);

      expect(again.outcome, WhatsAppApprovalOutcome.notPending);
      expect(bridge.replyCalls, hasLength(1));
    });

    test('id inexistente não explode a tela', () async {
      final result = await service.approve('nao-existe');
      expect(result.outcome, WhatsAppApprovalOutcome.notFound);
    });

    test('texto vazio ou acima de 4096 é recusado', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final draft = interactions.all.single;

      expect(
        (await service.approve(draft.id, text: '   ')).outcome,
        WhatsAppApprovalOutcome.invalidText,
      );
      expect(
        (await service.approve(draft.id, text: 'a' * 4097)).outcome,
        WhatsAppApprovalOutcome.invalidText,
      );
      expect(
        (await service.updateDraft(draft.id, '')).outcome,
        WhatsAppApprovalOutcome.invalidText,
      );
      expect(bridge.replyCalls, isEmpty);
    });

    test('modo automático continua enviando na hora (compatibilidade D1)',
        () async {
      final result = await service.sync();

      expect(result.drafted, 0);
      expect(result.replied, 1);
      expect(bridge.replyCalls, hasLength(1));
      expect(interactions.all.single.status, WhatsAppInteractionStatus.replied);
    });

    test('wamid duplicado não gera rascunho novo', () async {
      await service.sync(policy: WhatsAppReplyPolicy.manualApproval);
      final second = await service.sync(
        policy: WhatsAppReplyPolicy.manualApproval,
      );

      expect(second.skippedDuplicates, 1);
      expect(second.drafted, 0);
      expect(interactions.all, hasLength(1));
    });
  });
}
