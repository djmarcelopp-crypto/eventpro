import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/whatsapp_auto_sync_provider.dart';
import '../providers/whatsapp_inbox_provider.dart';
import '../services/whatsapp_auto_sync.dart';

/// D1 — hospeda o timer de sincronização automática do WhatsApp.
///
/// Vive no shell da aplicação para que os ciclos rodem enquanto o OPPER PRO
/// estiver aberto, em qualquer tela: o atendimento automático não pode
/// depender de o operador estar parado na tela do WhatsApp.
///
/// Não interfere no layout — apenas repassa o [child] intacto.
class WhatsAppAutoSyncHost extends ConsumerStatefulWidget {
  const WhatsAppAutoSyncHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<WhatsAppAutoSyncHost> createState() =>
      _WhatsAppAutoSyncHostState();
}

class _WhatsAppAutoSyncHostState extends ConsumerState<WhatsAppAutoSyncHost>
    with WidgetsBindingObserver {
  late final WhatsAppAutoSync _autoSync;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _autoSync = WhatsAppAutoSync(
      onTick: () => ref.read(whatsappInboxProvider.notifier).sync(silent: true),
    );
    if (ref.read(whatsappAutoSyncEnabledProvider)) {
      _autoSync.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSync.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    _applyState();
  }

  /// Liga o timer apenas quando a automação está habilitada **e** o app está
  /// em primeiro plano — evita rede e chamadas ao relé em segundo plano.
  void _applyState() {
    final shouldRun = _foreground && ref.read(whatsappAutoSyncEnabledProvider);
    if (shouldRun) {
      _autoSync.start();
    } else {
      _autoSync.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reage ao ligar/desligar do toggle sem recriar o timer.
    ref.listen(whatsappAutoSyncEnabledProvider, (_, _) => _applyState());
    return widget.child;
  }
}
