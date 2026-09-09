/// D1 — uma mensagem inbound pendente no relé WhatsApp (bridge).
class WhatsAppInboundMessage {
  const WhatsAppInboundMessage({
    required this.id,
    required this.wamid,
    required this.conversationId,
    required this.from,
    required this.messageType,
    this.content,
    this.timestamp,
  });

  /// Id do registro no relé (usado para marcar como processada).
  final String id;

  /// Id da mensagem na Meta — chave de idempotência.
  final String wamid;

  final String conversationId;

  /// Telefone do remetente (somente dígitos, ex.: 5511999998888).
  final String from;

  /// `text` | `button` | ...
  final String messageType;

  /// Conteúdo quando suportado (null para tipos não suportados).
  final String? content;

  /// Epoch seconds informado pela Meta.
  final int? timestamp;
}
