import 'package:eventpro/features/whatsapp/data/repositories/whatsapp_interaction_repository.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_exception.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_inbound_message.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_sync_result.dart';

import 'whatsapp_client_resolver.dart';
import 'whatsapp_response_builder.dart';

/// D1 — orquestra o ciclo completo de uma sincronização do inbox WhatsApp:
///
/// buscar pendentes no relé → registrar localmente → resolver
/// (telefone → cliente → orçamento) → responder deterministicamente → enviar
/// pela Meta → marcar como processada no relé.
///
/// Idempotência local por `wamid` reforça a deduplicação do bridge: uma
/// mensagem já registrada nunca é reprocessada nem re-respondida.
class WhatsAppInboxService {
  WhatsAppInboxService({
    required this._bridge,
    required this._resolver,
    required this._responseBuilder,
    required this._interactions,
    DateTime Function()? now,
    String Function()? idGenerator,
  }) : _now = now ?? DateTime.now,
       _newId = idGenerator ?? _defaultId;

  final WhatsAppBridgeClient _bridge;
  final WhatsAppClientResolver _resolver;
  final WhatsAppResponseBuilder _responseBuilder;
  final WhatsAppInteractionRepository _interactions;
  final DateTime Function() _now;
  final String Function() _newId;

  static String _defaultId() => 'wa-${DateTime.now().microsecondsSinceEpoch}';

  /// Busca e processa até [limit] mensagens pendentes.
  Future<WhatsAppSyncResult> sync({int limit = 20}) async {
    final page = await _bridge.fetchInbox(limit: limit);

    var processed = 0;
    var replied = 0;
    var failed = 0;
    var skippedDuplicates = 0;
    final processedIds = <String>[];

    for (final message in page.messages) {
      if (await _interactions.existsWamid(message.wamid)) {
        skippedDuplicates++;
        continue;
      }

      final received = _recordReceived(message);
      await _interactions.upsert(received);
      processedIds.add(message.id);

      final resolution = await _resolve(message);
      final replyText = _buildReplyText(message, resolution);

      if (replyText == null) {
        processed++;
        continue;
      }

      try {
        final result = await _bridge.sendReply(
          to: message.from,
          text: replyText,
        );
        if (result.sent) {
          replied++;
          await _interactions.upsert(
            _recordReplied(received, resolution, replyText),
          );
        } else {
          failed++;
          await _interactions.upsert(
            _recordFailed(
              received,
              errorCode: result.errorCode ?? 'provider_error',
            ),
          );
        }
      } on WhatsAppBridgeException catch (error) {
        failed++;
        await _interactions.upsert(
          _recordFailed(received, errorCode: error.failure.name),
        );
      }
      processed++;
    }

    if (processedIds.isNotEmpty) {
      await _bridge.markProcessed(processedIds);
    }

    return WhatsAppSyncResult(
      fetched: page.messages.length,
      processed: processed,
      replied: replied,
      failed: failed,
      skippedDuplicates: skippedDuplicates,
    );
  }

  Future<WhatsAppClientResolution> _resolve(
    WhatsAppInboundMessage message,
  ) async {
    final text = message.content;
    if (text == null || text.trim().isEmpty) {
      return const WhatsAppClientResolution(
        kind: WhatsAppClientResolutionKind.unknownContact,
      );
    }
    return _resolver.resolve(phone: message.from);
  }

  String? _buildReplyText(
    WhatsAppInboundMessage message,
    WhatsAppClientResolution resolution,
  ) {
    final text = message.content;
    if (text == null || text.trim().isEmpty) {
      return _responseBuilder.unsupported();
    }
    if (_responseBuilder.isGreeting(text)) {
      return _responseBuilder.greetingFor(resolution);
    }
    return _responseBuilder.buildFor(resolution);
  }

  WhatsAppInteraction _recordReceived(WhatsAppInboundMessage message) {
    final now = _now();
    return WhatsAppInteraction(
      id: _newId(),
      wamid: message.wamid,
      direction: WhatsAppInteractionDirection.inbound,
      contactIdentifier: message.from,
      messageType: message.messageType,
      content: message.content,
      status: WhatsAppInteractionStatus.received,
      createdAt: now,
      updatedAt: now,
    );
  }

  WhatsAppInteraction _recordReplied(
    WhatsAppInteraction received,
    WhatsAppClientResolution resolution,
    String replyText,
  ) {
    final now = _now();
    return received.copyWith(
      status: WhatsAppInteractionStatus.replied,
      resolvedClientId: resolution.client?.id,
      resolvedQuoteId: resolution.quotes.length == 1
          ? resolution.quotes.first.id
          : null,
      replyContent: replyText,
      processedAt: now,
      sentAt: now,
      updatedAt: now,
    );
  }

  WhatsAppInteraction _recordFailed(
    WhatsAppInteraction received, {
    required String errorCode,
  }) {
    final now = _now();
    return received.copyWith(
      status: WhatsAppInteractionStatus.failed,
      errorCode: errorCode,
      processedAt: now,
      updatedAt: now,
    );
  }
}
