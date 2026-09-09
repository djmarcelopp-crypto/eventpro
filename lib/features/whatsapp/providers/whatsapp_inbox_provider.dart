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
  @override
  Future<WhatsAppInboxState> build() async {
    final interactions = await ref
        .watch(whatsappInteractionRepositoryProvider)
        .listAll();
    return WhatsAppInboxState(interactions: interactions);
  }

  /// Busca mensagens pendentes no relé, processa deterministicamente, envia
  /// respostas e atualiza o histórico local.
  Future<WhatsAppInboxState> sync() async {
    final service = ref.read(whatsappInboxServiceProvider);
    state = const AsyncLoading<WhatsAppInboxState>();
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
      final next = WhatsAppInboxState(
        interactions: state.value?.interactions ?? const [],
        lastErrorMessage: error.userMessage,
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
