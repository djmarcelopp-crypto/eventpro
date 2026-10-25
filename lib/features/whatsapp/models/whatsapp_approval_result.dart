/// D1.1 — desfecho de uma tentativa de aprovar/descartar um rascunho.
enum WhatsAppApprovalOutcome {
  /// Resposta enviada pela Meta e registrada como `replied`.
  sent,

  /// O provedor recusou o envio (registrado como `failed` com `errorCode`).
  failed,

  /// Rascunho descartado: nunca será enviado.
  discarded,

  /// Rascunho editado e mantido aguardando aprovação.
  updated,

  /// Não existe interação local com esse id.
  notFound,

  /// A interação não está aguardando aprovação (já enviada, descartada...).
  notPending,

  /// Fora da janela de 24 h: texto livre seria recusado com `131047`.
  expiredWindow,

  /// Texto vazio ou acima do limite aceito pela Meta (4096 caracteres).
  invalidText,
}

/// D1.1 — resultado de aprovar, editar ou descartar um rascunho.
class WhatsAppApprovalResult {
  const WhatsAppApprovalResult({
    required this.outcome,
    this.errorCode,
    this.interactionId,
  });

  final WhatsAppApprovalOutcome outcome;

  /// Código estruturado do provedor (ex.: `131047`, `provider_error`).
  final String? errorCode;

  /// Id da interação afetada, quando existia.
  final String? interactionId;

  bool get sent => outcome == WhatsAppApprovalOutcome.sent;
  bool get ok =>
      outcome == WhatsAppApprovalOutcome.sent ||
      outcome == WhatsAppApprovalOutcome.discarded ||
      outcome == WhatsAppApprovalOutcome.updated;
}
