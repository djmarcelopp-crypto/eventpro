import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/whatsapp/data/repositories/drift_whatsapp_interaction_repository.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:flutter_test/flutter_test.dart';

WhatsAppInteraction _interaction({
  required String id,
  required String wamid,
  WhatsAppInteractionStatus status = WhatsAppInteractionStatus.replied,
  String? resolvedClientId,
  String? resolvedQuoteId,
  String? replyContent,
  String? errorCode,
  DateTime? createdAt,
}) {
  final now = createdAt ?? DateTime(2026, 8, 27, 12, 0);
  return WhatsAppInteraction(
    id: id,
    wamid: wamid,
    direction: WhatsAppInteractionDirection.inbound,
    contactIdentifier: '5511999998888',
    messageType: 'text',
    content: 'Olá',
    status: status,
    resolvedClientId: resolvedClientId,
    resolvedQuoteId: resolvedQuoteId,
    replyContent: replyContent,
    errorCode: errorCode,
    createdAt: now,
    updatedAt: now,
    processedAt: status == WhatsAppInteractionStatus.received ? null : now,
    sentAt: status == WhatsAppInteractionStatus.replied ? now : null,
  );
}

void main() {
  group('DriftWhatsAppInteractionRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftWhatsAppInteractionRepository repository;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('whatsapp_interaction_');
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftWhatsAppInteractionRepository(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('upsert insere e listAll retorna em ordem de criação', () async {
      await repository.upsert(
        _interaction(
          id: 'i1',
          wamid: 'w1',
          createdAt: DateTime(2026, 8, 27, 10),
        ),
      );
      await repository.upsert(
        _interaction(
          id: 'i2',
          wamid: 'w2',
          createdAt: DateTime(2026, 8, 27, 11),
        ),
      );

      final all = await repository.listAll();

      expect(all, hasLength(2));
      expect(all.first.wamid, 'w2'); // mais recente primeiro
    });

    test('upsert com mesmo id atualiza em vez de duplicar', () async {
      await repository.upsert(_interaction(id: 'i1', wamid: 'w1'));
      await repository.upsert(
        _interaction(
          id: 'i1',
          wamid: 'w1',
          status: WhatsAppInteractionStatus.failed,
          errorCode: 'rateLimited',
        ),
      );

      final all = await repository.listAll();

      expect(all, hasLength(1));
      expect(all.single.status, WhatsAppInteractionStatus.failed);
      expect(all.single.errorCode, 'rateLimited');
    });

    test('findByWamid e existsWamid refletem o registro', () async {
      await repository.upsert(_interaction(id: 'i1', wamid: 'wamid-x'));

      expect(await repository.existsWamid('wamid-x'), isTrue);
      expect(await repository.existsWamid('wamid-inexistente'), isFalse);

      final found = await repository.findByWamid('wamid-x');
      expect(found?.id, 'i1');
      expect(found?.direction, WhatsAppInteractionDirection.inbound);
      expect(found?.contactIdentifier, '5511999998888');

      expect(await repository.findByWamid('wamid-inexistente'), isNull);
    });

    test('ciclo completo preserva resolução e resposta', () async {
      final interaction = _interaction(
        id: 'i1',
        wamid: 'w1',
        status: WhatsAppInteractionStatus.replied,
        resolvedClientId: 'client-1',
        resolvedQuoteId: 'quote-1',
        replyContent: 'Olá Ana!',
      );
      await repository.upsert(interaction);

      final loaded = await repository.findByWamid('w1');

      expect(loaded?.resolvedClientId, 'client-1');
      expect(loaded?.resolvedQuoteId, 'quote-1');
      expect(loaded?.replyContent, 'Olá Ana!');
      expect(loaded?.processedAt, isNotNull);
      expect(loaded?.sentAt, isNotNull);
    });
  });
}
