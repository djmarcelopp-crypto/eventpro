import 'package:eventpro/features/whatsapp/data/repositories/whatsapp_interaction_repository.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_exception.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_approval_result.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_inbound_message.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_reply_policy.dart';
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
///
/// D1.1 — modo de envio configurável. Em [WhatsAppReplyPolicy.manualApproval]
/// a resposta é gravada como rascunho (`awaitingApproval`) e **nada** é enviado
/// até um operador chamar [approve]. Nenhuma coluna nova no banco: o texto
/// proposto usa `replyContent`, que já existia.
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

  /// Limite de caracteres aceito pela Cloud API para `text.body`.
  static const maxReplyTextLength = 4096;

  /// Código que a Meta devolve ao recusar texto livre fora da janela de 24 h.
  static const outsideWindowErrorCode = 'outside_window';

  static String _defaultId() => 'wa-${DateTime.now().microsecondsSinceEpoch}';

  /// Busca e processa até [limit] mensagens pendentes.
  ///
  /// [policy] decide entre enviar na hora (padrão, comportamento original) ou
  /// apenas preparar o rascunho para aprovação humana.
  Future<WhatsAppSyncResult> sync({
    int limit = 20,
    WhatsAppReplyPolicy policy = WhatsAppReplyPolicy.automatic,
  }) async {
    final page = await _bridge.fetchInbox(limit: limit);

    var processed = 0;
    var replied = 0;
    var drafted = 0;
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

      if (policy == WhatsAppReplyPolicy.manualApproval) {
        await _interactions.upsert(
          _recordDraft(received, resolution, replyText),
        );
        drafted++;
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
      drafted: drafted,
    );
  }

  /// D1.1 — envia um rascunho aprovado pelo operador.
  ///
  /// [text] permite aprovar com ajustes sem gravar antes. Recusa com
  /// [WhatsAppApprovalOutcome.expiredWindow] quando a janela de 24 h já passou:
  /// a Meta devolveria `131047` e o texto livre seria perdido.
  Future<WhatsAppApprovalResult> approve(
    String interactionId, {
    String? text,
  }) async {
    final interaction = await _interactions.findById(interactionId);
    if (interaction == null) {
      return WhatsAppApprovalOutcome.notFound.wrap();
    }
    if (!interaction.isAwaitingApproval) {
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.notPending,
        interactionId: interaction.id,
      );
    }

    final body = (text ?? interaction.replyContent ?? '').trim();
    if (body.isEmpty || body.length > maxReplyTextLength) {
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.invalidText,
        interactionId: interaction.id,
      );
    }

    final now = _now();
    if (!interaction.canReplyWithFreeText(now)) {
      // Mantém o rascunho visível, marcado com o motivo, para o operador
      // decidir se usa template em vez de perder o contexto.
      await _interactions.upsert(
        interaction.copyWith(
          replyContent: body,
          errorCode: outsideWindowErrorCode,
          updatedAt: now,
        ),
      );
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.expiredWindow,
        errorCode: outsideWindowErrorCode,
        interactionId: interaction.id,
      );
    }

    try {
      final result = await _bridge.sendReply(
        to: interaction.contactIdentifier,
        text: body,
      );
      if (result.sent) {
        await _interactions.upsert(
          interaction.copyWith(
            status: WhatsAppInteractionStatus.replied,
            replyContent: body,
            processedAt: now,
            sentAt: now,
            updatedAt: now,
          ),
        );
        return WhatsAppApprovalResult(
          outcome: WhatsAppApprovalOutcome.sent,
          interactionId: interaction.id,
        );
      }
      final code = result.errorCode ?? 'provider_error';
      await _interactions.upsert(
        interaction.copyWith(
          status: WhatsAppInteractionStatus.failed,
          replyContent: body,
          errorCode: code,
          processedAt: now,
          updatedAt: now,
        ),
      );
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.failed,
        errorCode: code,
        interactionId: interaction.id,
      );
    } on WhatsAppBridgeException catch (error) {
      await _interactions.upsert(
        interaction.copyWith(
          status: WhatsAppInteractionStatus.failed,
          replyContent: body,
          errorCode: error.failure.name,
          processedAt: now,
          updatedAt: now,
        ),
      );
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.failed,
        errorCode: error.failure.name,
        interactionId: interaction.id,
      );
    }
  }

  /// D1.1 — edita o texto de um rascunho ainda pendente.
  Future<WhatsAppApprovalResult> updateDraft(
    String interactionId,
    String text,
  ) async {
    final interaction = await _interactions.findById(interactionId);
    if (interaction == null) {
      return WhatsAppApprovalOutcome.notFound.wrap();
    }
    if (!interaction.isAwaitingApproval) {
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.notPending,
        interactionId: interaction.id,
      );
    }
    final body = text.trim();
    if (body.isEmpty || body.length > maxReplyTextLength) {
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.invalidText,
        interactionId: interaction.id,
      );
    }
    await _interactions.upsert(
      interaction.copyWith(replyContent: body, updatedAt: _now()),
    );
    return WhatsAppApprovalResult(
      outcome: WhatsAppApprovalOutcome.updated,
      interactionId: interaction.id,
    );
  }

  /// D1.1 — descarta o rascunho sem responder o cliente.
  Future<WhatsAppApprovalResult> discard(String interactionId) async {
    final interaction = await _interactions.findById(interactionId);
    if (interaction == null) {
      return WhatsAppApprovalOutcome.notFound.wrap();
    }
    if (!interaction.isAwaitingApproval) {
      return WhatsAppApprovalResult(
        outcome: WhatsAppApprovalOutcome.notPending,
        interactionId: interaction.id,
      );
    }
    final now = _now();
    await _interactions.upsert(
      interaction.copyWith(
        status: WhatsAppInteractionStatus.discarded,
        processedAt: now,
        updatedAt: now,
      ),
    );
    return WhatsAppApprovalResult(
      outcome: WhatsAppApprovalOutcome.discarded,
      interactionId: interaction.id,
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

  /// D1.1 — registra a resposta proposta sem enviar nada.
  WhatsAppInteraction _recordDraft(
    WhatsAppInteraction received,
    WhatsAppClientResolution resolution,
    String replyText,
  ) {
    return received.copyWith(
      status: WhatsAppInteractionStatus.awaitingApproval,
      resolvedClientId: resolution.client?.id,
      resolvedQuoteId: resolution.quotes.length == 1
          ? resolution.quotes.first.id
          : null,
      replyContent: replyText,
      updatedAt: _now(),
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

extension _ApprovalOutcomeWrap on WhatsAppApprovalOutcome {
  WhatsAppApprovalResult wrap() => WhatsAppApprovalResult(outcome: this);
}
