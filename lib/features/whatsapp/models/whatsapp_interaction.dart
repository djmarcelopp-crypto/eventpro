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

  /// D1.1 — resposta pronta, aguardando aprovação humana antes do envio.
  ///
  /// O texto proposto fica em [WhatsAppInteraction.replyContent] e nada é
  /// enviado à Meta enquanto o operador não aprovar. Estado novo, sem
  /// migração de schema: a coluna `status` é texto livre.
  awaitingApproval,

  /// D1.1 — rascunho descartado pelo operador: nunca será enviado.
  discarded,
}

/// D1 — registro local de uma interação WhatsApp no SQLite do OPPER PRO.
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

  /// D1.1 — rascunho pendente de aprovação humana.
  bool get isAwaitingApproval =>
      status == WhatsAppInteractionStatus.awaitingApproval;

  /// D1.1 — prazo de resposta livre ao cliente (janela de 24 h da Meta).
  ///
  /// Fora dessa janela a Cloud API recusa texto livre (erro `131047`) e só
  /// aceita template aprovado. A referência é o instante em que a mensagem
  /// do cliente entrou no relé ([createdAt]).
  static const freeReplyWindow = Duration(hours: 24);

  /// D1.1 — `true` quando ainda é possível responder com texto livre.
  bool canReplyWithFreeText(DateTime now) {
    final elapsed = now.difference(createdAt);
    return !elapsed.isNegative && elapsed < freeReplyWindow;
  }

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
