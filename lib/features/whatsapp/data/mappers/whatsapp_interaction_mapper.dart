import 'package:drift/drift.dart';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';

/// D1 — conversão WhatsAppInteraction (domínio) ↔ linhas Drift.
class WhatsAppInteractionMapper {
  const WhatsAppInteractionMapper();

  WhatsAppInteractionsCompanion toCompanion(WhatsAppInteraction interaction) {
    return WhatsAppInteractionsCompanion.insert(
      id: interaction.id,
      wamid: interaction.wamid,
      direction: interaction.direction.name,
      contactIdentifier: interaction.contactIdentifier,
      messageType: Value(interaction.messageType),
      content: Value<String?>(interaction.content),
      status: interaction.status.name,
      resolvedClientId: Value<String?>(interaction.resolvedClientId),
      resolvedQuoteId: Value<String?>(interaction.resolvedQuoteId),
      replyContent: Value<String?>(interaction.replyContent),
      errorCode: Value<String?>(interaction.errorCode),
      createdAt: interaction.createdAt.millisecondsSinceEpoch,
      updatedAt: interaction.updatedAt.millisecondsSinceEpoch,
      processedAt: Value<int?>(interaction.processedAt?.millisecondsSinceEpoch),
      sentAt: Value<int?>(interaction.sentAt?.millisecondsSinceEpoch),
    );
  }

  WhatsAppInteraction toDomain(WhatsAppInteractionRow row) {
    return WhatsAppInteraction(
      id: row.id,
      wamid: row.wamid,
      direction:
          WhatsAppInteractionDirection.values.asNameMap()[row.direction] ??
          WhatsAppInteractionDirection.inbound,
      contactIdentifier: row.contactIdentifier,
      messageType: row.messageType,
      content: row.content,
      status:
          WhatsAppInteractionStatus.values.asNameMap()[row.status] ??
          WhatsAppInteractionStatus.received,
      resolvedClientId: row.resolvedClientId,
      resolvedQuoteId: row.resolvedQuoteId,
      replyContent: row.replyContent,
      errorCode: row.errorCode,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt),
      processedAt: row.processedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.processedAt!),
      sentAt: row.sentAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.sentAt!),
    );
  }
}
