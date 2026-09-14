import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import 'models/whatsapp_interaction.dart';
import 'providers/whatsapp_auto_sync_provider.dart';
import 'providers/whatsapp_inbox_provider.dart';
import 'services/whatsapp_auto_sync.dart';

/// D1 — tela WhatsApp: sincronização manual do inbox do relé e histórico local
/// das interações processadas pelo EventPRO.
class WhatsAppScreen extends ConsumerWidget {
  const WhatsAppScreen({super.key});

  static const _maxContentWidth = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(whatsappInboxProvider);

    return Scaffold(
      appBar: const AppPageHeader(title: 'WhatsApp', forceBack: true),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            key: const Key('whatsapp_scroll'),
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SyncCard(inbox: inbox),
                    const SizedBox(height: 24),
                    Text('Histórico local', style: AppTextStyles.titleMedium),
                    const SizedBox(height: 12),
                    inbox.when(
                      data: (state) =>
                          _InteractionHistory(interactions: state.interactions),
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (error, _) => _ErrorCard(message: '$error'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SyncCard extends ConsumerWidget {
  const _SyncCard({required this.inbox});

  final AsyncValue<WhatsAppInboxState> inbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSyncing = inbox.isLoading;
    final state = inbox.value;
    final autoSyncEnabled = ref.watch(whatsappAutoSyncEnabledProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sincronização', style: AppTextStyles.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Busca as mensagens recebidas pelo WhatsApp, identifica o '
              'contato e responde automaticamente.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('whatsapp_auto_sync_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: autoSyncEnabled,
              onChanged: (value) => ref
                  .read(whatsappAutoSyncEnabledProvider.notifier)
                  .setEnabled(value),
              title: Text(
                'Sincronização automática',
                style: AppTextStyles.bodyMedium,
              ),
              subtitle: Text(
                autoSyncEnabled
                    ? 'Busca novas mensagens a cada '
                          '${WhatsAppAutoSync.defaultInterval.inSeconds} '
                          'segundos enquanto o app estiver aberto.'
                    : 'Desligada: as mensagens só são buscadas ao tocar em '
                          'Sincronizar agora.',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('whatsapp_sync_button'),
                onPressed: isSyncing
                    ? null
                    : () => ref.read(whatsappInboxProvider.notifier).sync(),
                icon: isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(isSyncing ? 'Sincronizando…' : 'Sincronizar agora'),
              ),
            ),
            if (state?.lastErrorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                state!.lastErrorMessage!,
                style: AppTextStyles.caption.copyWith(color: AppColors.error),
              ),
            ],
            if (state?.lastSync != null) ...[
              const SizedBox(height: 12),
              _SyncSummary(summary: state!.lastSync!),
            ],
          ],
        ),
      ),
    );
  }
}

class _SyncSummary extends StatelessWidget {
  const _SyncSummary({required this.summary});

  final dynamic summary;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Última sincronização: ${summary.fetched} recebidas, '
      '${summary.replied} respondidas, ${summary.failed} falhas, '
      '${summary.skippedDuplicates} duplicadas.',
      style: AppTextStyles.caption,
    );
  }
}

class _InteractionHistory extends StatelessWidget {
  const _InteractionHistory({required this.interactions});

  final List<WhatsAppInteraction> interactions;

  @override
  Widget build(BuildContext context) {
    if (interactions.isEmpty) {
      return const _EmptyHistory();
    }
    return Column(
      children: [
        for (final interaction in interactions)
          _InteractionTile(interaction: interaction),
      ],
    );
  }
}

class _InteractionTile extends StatelessWidget {
  const _InteractionTile({required this.interaction});

  final WhatsAppInteraction interaction;

  @override
  Widget build(BuildContext context) {
    final status = interaction.status;
    final statusColor = switch (status) {
      WhatsAppInteractionStatus.replied => AppColors.success,
      WhatsAppInteractionStatus.failed => AppColors.error,
      WhatsAppInteractionStatus.processed => AppColors.primary,
      WhatsAppInteractionStatus.received => AppColors.secondaryText,
    };
    final time = interaction.createdAt;

    return Card(
      child: ListTile(
        leading: Icon(
          interaction.isInbound ? Icons.call_received : Icons.call_made,
          color: interaction.isInbound
              ? AppColors.primary
              : AppColors.secondaryText,
        ),
        title: Text(
          interaction.content?.replaceAll('\n', ' ') ??
              'Mensagem sem texto (${interaction.messageType})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodyMedium,
        ),
        subtitle: Text(
          '${interaction.contactIdentifier} · '
          '${_formatTime(time)} · ${status.name}',
          style: AppTextStyles.caption.copyWith(color: AppColors.secondaryText),
        ),
        trailing: Icon(Icons.circle, size: 10, color: statusColor),
      ),
    );
  }

  static String _formatTime(DateTime time) {
    final day = time.day.toString().padLeft(2, '0');
    final month = time.month.toString().padLeft(2, '0');
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$day/$month/${time.year} $hour:$minute';
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            'Nenhuma interação WhatsApp registrada ainda.\n'
            'Aguarde o webhook chegar no relé e clique em Sincronizar agora.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          message,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
        ),
      ),
    );
  }
}
