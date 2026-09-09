import 'package:flutter_riverpod/flutter_riverpod.dart';

/// D1 — configuração do relé WhatsApp (`whatsapp-bridge`).
///
/// Lida em tempo de compilação via `--dart-define`:
///   `WHATSAPP_BRIDGE_ENDPOINT=https://<proj>.supabase.co/functions/v1/whatsapp-bridge`
///   `WHATSAPP_BRIDGE_KEY=<BRIDGE_API_KEY do bridge>`
///
/// O BRIDGE_API_KEY é um secret compartilhado app↔servidor (nunca o
/// service_role do Supabase nem tokens da Meta). Sem configuração o app
/// falha de forma determinística ([isConfigured] false).
const String _whatsappBridgeEndpoint = String.fromEnvironment(
  'WHATSAPP_BRIDGE_ENDPOINT',
);
const String _whatsappBridgeKey = String.fromEnvironment('WHATSAPP_BRIDGE_KEY');

class WhatsAppBridgeConfig {
  const WhatsAppBridgeConfig({required this.endpoint, required this.apiKey});

  final String endpoint;
  final String apiKey;

  bool get isConfigured => endpoint.isNotEmpty && apiKey.isNotEmpty;
}

final whatsappBridgeConfigProvider = Provider<WhatsAppBridgeConfig>((ref) {
  return WhatsAppBridgeConfig(
    endpoint: _whatsappBridgeEndpoint,
    apiKey: _whatsappBridgeKey,
  );
});
