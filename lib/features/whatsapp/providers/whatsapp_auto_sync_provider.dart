import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'whatsapp_bridge_config_provider.dart';

/// D1 — liga/desliga a sincronização automática do WhatsApp.
///
/// Padrão: **ligada quando o bridge está configurado neste build** — o
/// propósito do canal é responder sem intervenção manual.
///
/// O estado é apenas em memória (o projeto não usa preferências
/// persistentes), então volta ao padrão ao reabrir o app. O botão manual da
/// tela continua sempre disponível, independentemente deste flag.
class WhatsAppAutoSyncEnabledNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(whatsappBridgeConfigProvider).isConfigured;

  void setEnabled(bool enabled) {
    if (state == enabled) return;
    state = enabled;
  }
}

final whatsappAutoSyncEnabledProvider =
    NotifierProvider<WhatsAppAutoSyncEnabledNotifier, bool>(
      WhatsAppAutoSyncEnabledNotifier.new,
    );
