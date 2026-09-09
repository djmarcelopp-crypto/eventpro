/// D1 — resultado do envio de resposta via `whatsapp-bridge`.
class WhatsAppReplyResult {
  const WhatsAppReplyResult({required this.sent, this.errorCode});

  final bool sent;

  /// Código de erro estruturado quando [sent] é false
  /// (`provider_error` | `rate_limited` | `invalid_token` | `unavailable`).
  final String? errorCode;

  bool get failed => !sent;
}
