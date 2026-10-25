import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'whatsapp_bridge_config_provider.dart';

/// D1.1 — liga/desliga a exigência de aprovação humana antes de enviar.
///
/// Padrão: **ligada** sempre que o bridge está configurado. Nenhuma resposta
/// sai para um cliente real sem alguém do escritório confirmar — a automação
/// passa a *preparar* a resposta, não a enviá-la. O modo automático (D1
/// original) continua existindo e pode ser religado pelo operador na tela.
///
/// O estado é apenas em memória (o projeto não usa preferências
/// persistentes), então volta ao padrão ao reabrir o app.
class WhatsAppManualApprovalEnabledNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(whatsappBridgeConfigProvider).isConfigured;

  void setEnabled(bool enabled) {
    if (state == enabled) return;
    state = enabled;
  }
}

final whatsappManualApprovalEnabledProvider =
    NotifierProvider<WhatsAppManualApprovalEnabledNotifier, bool>(
      WhatsAppManualApprovalEnabledNotifier.new,
    );
