import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/whatsapp_bridge_exception.dart';
import '../models/whatsapp_interaction.dart';
import '../models/whatsapp_sync_result.dart';
import 'whatsapp_inbox_service_provider.dart';
import 'whatsapp_interaction_repository_provider.dart';

/// Estado da tela WhatsApp: histórico local de interações + último sync.
class WhatsAppInboxState {
  const WhatsAppInboxState({
    this.interactions = const [],
    this.lastSync,
    this.lastErrorMessage,
  });

  final List<WhatsAppInteraction> interactions;
  final WhatsAppSyncResult? lastSync;
  final String? lastErrorMessage;

  bool get isConfiguredError =>
      lastErrorMessage?.contains('não configurado') == true;

  WhatsAppInboxState copyWith({
    List<WhatsAppInteraction>? interactions,
    WhatsAppSyncResult? lastSync,
    String? lastErrorMessage,
  }) {
    return WhatsAppInboxState(
      interactions: interactions ?? this.interactions,
      lastSync: lastSync ?? this.lastSync,
      lastErrorMessage: lastErrorMessage ?? this.lastErrorMessage,
    );
  }
}

class WhatsAppInboxNotifier extends AsyncNotifier<WhatsAppInboxState> {
  Future<WhatsAppInboxState>? _inFlight;

  @override
  Future<WhatsAppInboxState> build() async {
    final interactions = await ref
        .watch(whatsappInteractionRepositoryProvider)
        .listAll();
    return WhatsAppInboxState(interactions: interactions);
  }

  /// Busca mensagens pendentes no relé, processa deterministicamente, envia
  /// respostas e atualiza o histórico local.
  ///
  /// [silent] evita entrar em `AsyncLoading`. É usado pelos ciclos
  /// automáticos do timer, que não devem piscar a tela nem desabilitar o
  /// botão manual a cada intervalo.
  Future<WhatsAppInboxState> sync({bool silent = false}) {
    // Guarda de reentrância: um ciclo já em andamento é reaproveitado em vez
    // de iniciar um segundo processamento concorrente sobre o mesmo inbox.
    final running = _inFlight;
    if (running != null) {
      // Pedido manual durante um ciclo silencioso: liga o carregamento para o
      // botão dar feedback, e reaproveita o ciclo que já está em voo.
      if (!silent) state = const AsyncLoading<WhatsAppInboxState>();
      return running;
    }

    final future = _runSync(silent: silent);
    _inFlight = future;
    // Libera a guarda ao terminar, com sucesso ou com erro.
    future.whenComplete(() => _inFlight = null).ignore();
    return future;
  }

  Future<WhatsAppInboxState> _runSync({required bool silent}) async {
    final service = ref.read(whatsappInboxServiceProvider);
    if (!silent) {
      state = const AsyncLoading<WhatsAppInboxState>();
    }
    try {
      final result = await service.sync();
      final interactions = await ref
          .read(whatsappInteractionRepositoryProvider)
          .listAll();
      final next = WhatsAppInboxState(
        interactions: interactions,
        lastSync: result,
      );
      state = AsyncData(next);
      return next;
    } on WhatsAppBridgeException catch (error) {
      final message = error.userMessage;
      final current = state.value;
      // Ciclo automático repetindo a mesma falha já exibida: não reescreve o
      // estado a cada intervalo (evita ruído na UI e rebuilds inúteis).
      if (silent && current?.lastErrorMessage == message) {
        return current!;
      }
      final next = WhatsAppInboxState(
        interactions: current?.interactions ?? const [],
        lastErrorMessage: message,
      );
      state = AsyncData(next);
      return next;
    }
  }
}

final whatsappInboxProvider =
    AsyncNotifierProvider<WhatsAppInboxNotifier, WhatsAppInboxState>(
      WhatsAppInboxNotifier.new,
    );
