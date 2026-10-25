import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/whatsapp_bridge_exception.dart';
import '../models/whatsapp_approval_result.dart';
import '../models/whatsapp_interaction.dart';
import '../models/whatsapp_reply_policy.dart';
import '../models/whatsapp_sync_result.dart';
import 'whatsapp_inbox_service_provider.dart';
import 'whatsapp_interaction_repository_provider.dart';
import 'whatsapp_manual_approval_provider.dart';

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

  /// D1.1 — rascunhos aguardando decisão do operador.
  List<WhatsAppInteraction> get pendingApprovals => interactions
      .where((interaction) => interaction.isAwaitingApproval)
      .toList(growable: false);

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
      // D1.1 — o modo vem do toggle da tela; o padrão é exigir aprovação.
      final policy = ref.read(whatsappManualApprovalEnabledProvider)
          ? WhatsAppReplyPolicy.manualApproval
          : WhatsAppReplyPolicy.automatic;
      final result = await service.sync(policy: policy);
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

  /// D1.1 — aprova e envia um rascunho. Recarrega o histórico ao final.
  Future<WhatsAppApprovalResult> approve(
    String interactionId, {
    String? text,
  }) async {
    final result = await ref
        .read(whatsappInboxServiceProvider)
        .approve(interactionId, text: text);
    await _reloadHistory();
    return result;
  }

  /// D1.1 — edita o texto do rascunho sem enviar.
  Future<WhatsAppApprovalResult> updateDraft(
    String interactionId,
    String text,
  ) async {
    final result = await ref
        .read(whatsappInboxServiceProvider)
        .updateDraft(interactionId, text);
    await _reloadHistory();
    return result;
  }

  /// D1.1 — descarta o rascunho sem responder o cliente.
  Future<WhatsAppApprovalResult> discard(String interactionId) async {
    final result = await ref
        .read(whatsappInboxServiceProvider)
        .discard(interactionId);
    await _reloadHistory();
    return result;
  }

  Future<void> _reloadHistory() async {
    final interactions = await ref
        .read(whatsappInteractionRepositoryProvider)
        .listAll();
    final current = state.value;
    state = AsyncData(
      WhatsAppInboxState(
        interactions: interactions,
        lastSync: current?.lastSync,
        lastErrorMessage: current?.lastErrorMessage,
      ),
    );
  }
}

final whatsappInboxProvider =
    AsyncNotifierProvider<WhatsAppInboxNotifier, WhatsAppInboxState>(
      WhatsAppInboxNotifier.new,
    );
