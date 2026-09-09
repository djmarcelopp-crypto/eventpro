import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/core/lookup/providers/http_client_provider.dart';

import '../data/whatsapp_bridge_client.dart';
import 'whatsapp_bridge_config_provider.dart';

final whatsappBridgeClientProvider = Provider<WhatsAppBridgeClient>((ref) {
  final config = ref.watch(whatsappBridgeConfigProvider);
  return WhatsAppBridgeClient(
    http: ref.watch(httpClientProvider),
    endpoint: config.endpoint,
    apiKey: config.apiKey,
  );
});
