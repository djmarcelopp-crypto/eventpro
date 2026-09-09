/// D1 — direção de uma interação WhatsApp.
enum WhatsAppInteractionDirection { inbound, outbound }

/// D1 — status do ciclo de processamento local de uma interação.
enum WhatsAppInteractionStatus {
  /// Recebida no relé e registrada localmente.
  received,

  /// Processada pelo resolvedor determinístico (com ou sem resposta).
  processed,

  /// Resposta enviada pela Meta com sucesso.
  replied,

  /// Falha no processamento ou no envio.
  failed,
}

/// D1 — registro local de uma interação WhatsApp no SQLite do EventPRO.
///
/// Permite histórico, contexto, auditoria e a evolução posterior para a
/// memória operacional do DJ PRO AI.
class WhatsAppInteraction {
  const WhatsAppInteraction({
    required this.id,
    required this.wamid,
    required this.direction,
    required this.contactIdentifier,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.messageType = 'text',
    this.content,
    this.resolvedClientId,
    this.resolvedQuoteId,
    this.replyContent,
    this.errorCode,
    this.processedAt,
    this.sentAt,
  });

  final String id;
  final String wamid;
  final WhatsAppInteractionDirection direction;

  /// Telefone do contato normalizado (somente dígitos).
  final String contactIdentifier;

  /// `text` | `button` | ...
  final String messageType;
  final String? content;
  final WhatsAppInteractionStatus status;

  /// Cliente resolvido (quando identificado).
  final String? resolvedClientId;

  /// Orçamento resolvido (quando há contexto suficiente).
  final String? resolvedQuoteId;

  /// Texto da resposta enviada (quando houve reply).
  final String? replyContent;

  /// Código de erro estruturado (quando o processamento falhou).
  final String? errorCode;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? processedAt;
  final DateTime? sentAt;

  bool get isInbound => direction == WhatsAppInteractionDirection.inbound;

  WhatsAppInteraction copyWith({
    String? content,
    String? messageType,
    WhatsAppInteractionStatus? status,
    String? resolvedClientId,
    String? resolvedQuoteId,
    String? replyContent,
    String? errorCode,
    DateTime? processedAt,
    DateTime? sentAt,
    DateTime? updatedAt,
  }) {
    return WhatsAppInteraction(
      id: id,
      wamid: wamid,
      direction: direction,
      contactIdentifier: contactIdentifier,
      messageType: messageType ?? this.messageType,
      content: content ?? this.content,
      status: status ?? this.status,
      resolvedClientId: resolvedClientId ?? this.resolvedClientId,
      resolvedQuoteId: resolvedQuoteId ?? this.resolvedQuoteId,
      replyContent: replyContent ?? this.replyContent,
      errorCode: errorCode ?? this.errorCode,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      processedAt: processedAt ?? this.processedAt,
      sentAt: sentAt ?? this.sentAt,
    );
  }
}
