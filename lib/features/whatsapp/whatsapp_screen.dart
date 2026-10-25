import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import 'models/whatsapp_approval_result.dart';
import 'models/whatsapp_interaction.dart';
import 'onboarding/whatsapp_onboarding_screen.dart';
import 'providers/whatsapp_auto_sync_provider.dart';
import 'providers/whatsapp_inbox_provider.dart';
import 'providers/whatsapp_manual_approval_provider.dart';
import 'services/whatsapp_auto_sync.dart';

/// D1 — tela WhatsApp: sincronização manual do inbox do relé e histórico local
/// das interações processadas pelo OPPER PRO.
///
/// D1.1 — quando a aprovação manual está ligada, as respostas propostas
/// aparecem em "Aguardando aprovação" e nada é enviado antes do clique em
/// "Aprovar e enviar".
class WhatsAppScreen extends ConsumerWidget {
  const WhatsAppScreen({super.key});

  static const _maxContentWidth = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(whatsappInboxProvider);
    final pending = inbox.value?.pendingApprovals ?? const [];

    return Scaffold(
      appBar: AppPageHeader(
        title: 'WhatsApp',
        forceBack: true,
        actions: [
          IconButton(
            key: const Key('whatsapp_connect_action'),
            tooltip: 'Conectar número (Embedded Signup)',
            icon: const Icon(Icons.link),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const WhatsAppOnboardingScreen(),
              ),
            ),
          ),
        ],
      ),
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
                    if (pending.isNotEmpty) ...[
                      _PendingApprovals(
                        drafts: pending,
                        onApprove: (draft) => _approve(context, ref, draft),
                        onEdit: (draft) => _edit(context, ref, draft),
                        onDiscard: (draft) => _discard(context, ref, draft),
                      ),
                      const SizedBox(height: 24),
                    ],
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

  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    WhatsAppInteraction draft,
  ) async {
    final result = await ref.read(whatsappInboxProvider.notifier).approve(
      draft.id,
    );
    if (!context.mounted) return;
    _showFeedback(context, result);
  }

  Future<void> _discard(
    BuildContext context,
    WidgetRef ref,
    WhatsAppInteraction draft,
  ) async {
    final result = await ref.read(whatsappInboxProvider.notifier).discard(
      draft.id,
    );
    if (!context.mounted) return;
    _showFeedback(context, result);
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    WhatsAppInteraction draft,
  ) async {
    final controller = TextEditingController(text: draft.replyContent ?? '');
    final edited = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Editar resposta'),
        content: TextField(
          key: const Key('whatsapp_edit_field'),
          controller: controller,
          maxLines: 6,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Mensagem que será enviada ao cliente',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('whatsapp_edit_save'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (edited == null || edited.isEmpty) return;
    final result = await ref
        .read(whatsappInboxProvider.notifier)
        .updateDraft(draft.id, edited);
    if (!context.mounted) return;
    _showFeedback(context, result);
  }

  void _showFeedback(BuildContext context, WhatsAppApprovalResult result) {
    final message = switch (result.outcome) {
      WhatsAppApprovalOutcome.sent => 'Resposta enviada.',
      WhatsAppApprovalOutcome.updated => 'Rascunho atualizado.',
      WhatsAppApprovalOutcome.discarded => 'Rascunho descartado.',
      WhatsAppApprovalOutcome.failed =>
        'Falha no envio (${result.errorCode ?? 'desconhecida'}).',
      WhatsAppApprovalOutcome.expiredWindow =>
        'Janela de 24 h expirada: use um template aprovado.',
      WhatsAppApprovalOutcome.notPending =>
        'Este rascunho já foi resolvido. Atualize a lista.',
      WhatsAppApprovalOutcome.notFound => 'Rascunho não encontrado.',
      WhatsAppApprovalOutcome.invalidText =>
        'Texto vazio ou acima de 4096 caracteres.',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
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
    final manualApproval = ref.watch(whatsappManualApprovalEnabledProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sincronização', style: AppTextStyles.titleMedium),
            const SizedBox(height: 8),
            Text(
              manualApproval
                  ? 'Busca as mensagens recebidas pelo WhatsApp, identifica o '
                        'contato e prepara a resposta para sua aprovação.'
                  : 'Busca as mensagens recebidas pelo WhatsApp, identifica o '
                        'contato e responde automaticamente.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('whatsapp_manual_approval_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: manualApproval,
              onChanged: (value) => ref
                  .read(whatsappManualApprovalEnabledProvider.notifier)
                  .setEnabled(value),
              title: Text(
                'Aprovar antes de enviar',
                style: AppTextStyles.bodyMedium,
              ),
              subtitle: Text(
                manualApproval
                    ? 'Nenhuma resposta sai sem o seu clique em '
                          '"Aprovar e enviar".'
                    : 'Atenção: as respostas são enviadas automaticamente, '
                          'sem revisão.',
                style: AppTextStyles.caption.copyWith(
                  color: manualApproval
                      ? AppColors.secondaryText
                      : AppColors.error,
                ),
              ),
            ),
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
    final drafted = summary.drafted as int;
    return Text(
      'Última sincronização: ${summary.fetched} recebidas, '
      '${summary.replied} respondidas, '
      '${drafted > 0 ? '$drafted aguardando aprovação, ' : ''}'
      '${summary.failed} falhas, '
      '${summary.skippedDuplicates} duplicadas.',
      style: AppTextStyles.caption,
    );
  }
}

/// D1.1 — fila de respostas preparadas que precisam de decisão humana.
class _PendingApprovals extends StatelessWidget {
  const _PendingApprovals({
    required this.drafts,
    required this.onApprove,
    required this.onEdit,
    required this.onDiscard,
  });

  final List<WhatsAppInteraction> drafts;
  final void Function(WhatsAppInteraction) onApprove;
  final void Function(WhatsAppInteraction) onEdit;
  final void Function(WhatsAppInteraction) onDiscard;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('whatsapp_pending_approvals'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aguardando aprovação (${drafts.length})',
              style: AppTextStyles.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Nada foi enviado. Revise e aprove cada resposta.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 12),
            for (final draft in drafts) ...[
              _DraftTile(
                draft: draft,
                onApprove: () => onApprove(draft),
                onEdit: () => onEdit(draft),
                onDiscard: () => onDiscard(draft),
              ),
              if (draft != drafts.last) const Divider(height: 24),
            ],
          ],
        ),
      ),
    );
  }
}

class _DraftTile extends StatelessWidget {
  const _DraftTile({
    required this.draft,
    required this.onApprove,
    required this.onEdit,
    required this.onDiscard,
  });

  final WhatsAppInteraction draft;
  final VoidCallback onApprove;
  final VoidCallback onEdit;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final received = draft.content?.trim();
    final proposed = draft.replyContent ?? '';
    final expired = !draft.canReplyWithFreeText(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          draft.contactIdentifier,
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        if (received != null && received.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Cliente: $received',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          proposed,
          style: AppTextStyles.bodyMedium,
        ),
        if (expired) ...[
          const SizedBox(height: 6),
          Text(
            'Janela de 24 h expirada — texto livre será recusado.',
            style: AppTextStyles.caption.copyWith(color: AppColors.error),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: Key('whatsapp_approve_${draft.id}'),
              onPressed: expired ? null : onApprove,
              icon: const Icon(Icons.send, size: 18),
              label: const Text('Aprovar e enviar'),
            ),
            OutlinedButton.icon(
              key: Key('whatsapp_edit_${draft.id}'),
              onPressed: onEdit,
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Editar'),
            ),
            TextButton(
              key: Key('whatsapp_discard_${draft.id}'),
              onPressed: onDiscard,
              child: const Text('Descartar'),
            ),
          ],
        ),
      ],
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
      // D1.1 — rascunho precisa saltar aos olhos.
      WhatsAppInteractionStatus.awaitingApproval => AppColors.warning,
      WhatsAppInteractionStatus.discarded => AppColors.secondaryText,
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
