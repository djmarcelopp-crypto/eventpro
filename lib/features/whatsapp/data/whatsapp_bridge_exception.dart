/// D1 — falhas estruturadas do relé WhatsApp (`whatsapp-bridge`).
enum WhatsAppBridgeFailure {
  /// Sem endpoint ou chave configurados no build (fail closed).
  notConfigured,

  /// O bridge rejeitou a credencial de aplicativo (BRIDGE_API_KEY).
  unauthorized,

  /// Limite de envio atingido na Meta (429).
  rateLimited,

  /// A Meta recusou a mensagem (token inválido ou erro de provedor).
  provider,

  /// Falha de rede ou timeout no caminho bridge/Meta.
  unavailable,

  /// Payload/resposta inesperada.
  unknown,
}

class WhatsAppBridgeException implements Exception {
  const WhatsAppBridgeException(this.failure, {this.message});

  final WhatsAppBridgeFailure failure;
  final String? message;

  String get userMessage => switch (failure) {
    WhatsAppBridgeFailure.notConfigured =>
      'WhatsApp não configurado neste build (defina WHATSAPP_BRIDGE_ENDPOINT e WHATSAPP_BRIDGE_KEY).',
    WhatsAppBridgeFailure.unauthorized =>
      'Credencial do bridge inválida. Verifique a configuração.',
    WhatsAppBridgeFailure.rateLimited =>
      'Limite de envio do WhatsApp atingido. Tente novamente mais tarde.',
    WhatsAppBridgeFailure.provider =>
      'O WhatsApp recusou o envio. Verifique o token e o número.',
    WhatsAppBridgeFailure.unavailable =>
      'Sem conexão com o relé WhatsApp. Tente novamente.',
    WhatsAppBridgeFailure.unknown =>
      message ?? 'Falha inesperada no WhatsApp. Tente novamente.',
  };
}
