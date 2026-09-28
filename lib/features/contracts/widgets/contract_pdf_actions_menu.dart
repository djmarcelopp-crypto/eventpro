import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../contracts_feedback.dart';
import '../models/contract.dart';
import '../pdf/providers/contract_pdf_detail_actions_controller.dart';

/// Menu ⋮ de ações do documento do contrato.
///
/// Visualizar / Baixar / Reenviar. Todas as ações são de CONSULTA e
/// DISTRIBUIÇÃO: o documento é sempre gerado a partir da fotografia congelada
/// do contrato ([ContractEventSnapshot]) e NENHUMA delas cria contrato, cria
/// snapshot ou altera `status`, `frozenAt`, orçamento ou financeiro.
class ContractPdfActionsMenu extends ConsumerWidget {
  const ContractPdfActionsMenu({
    super.key,
    required this.contract,
    required this.onViewPdf,
  });

  final Contract contract;

  /// Abre a visualização do PDF (somente leitura).
  final VoidCallback onViewPdf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.watch(
      contractPdfDetailActionsControllerProvider(contract.id),
    );
    final busy = actions.busy;

    return PopupMenuButton<_ContractPdfMenuAction>(
      key: const Key('contract_detail_actions_menu'),
      tooltip: 'Ações do contrato',
      enabled: !busy,
      color: AppColors.surface,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 232),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      icon: busy
          ? const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            )
          : const Icon(
              Icons.more_vert,
              key: Key('contract_detail_actions_menu_icon'),
            ),
      onSelected: (action) {
        switch (action) {
          case _ContractPdfMenuAction.viewPdf:
            onViewPdf();
          case _ContractPdfMenuAction.downloadPdf:
            _handleDownload(context, ref);
          case _ContractPdfMenuAction.resendContract:
            _handleResend(context, ref);
        }
      },
      itemBuilder: (context) => [
        _buildItem(
          key: 'contract_action_view_pdf',
          value: _ContractPdfMenuAction.viewPdf,
          icon: AppIconGlyph.eye,
          label: 'Visualizar PDF',
        ),
        _buildItem(
          key: 'contract_action_download_pdf',
          value: _ContractPdfMenuAction.downloadPdf,
          icon: AppIconGlyph.pdf,
          label: 'Baixar PDF',
        ),
        _buildItem(
          key: 'contract_action_resend',
          value: _ContractPdfMenuAction.resendContract,
          icon: AppIconGlyph.send,
          label: 'Reenviar contrato',
        ),
      ],
    );
  }

  PopupMenuItem<_ContractPdfMenuAction> _buildItem({
    required String key,
    required _ContractPdfMenuAction value,
    required AppIconGlyph icon,
    required String label,
  }) {
    return PopupMenuItem<_ContractPdfMenuAction>(
      key: Key(key),
      value: value,
      height: 44,
      child: Row(
        children: [
          AppIcon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDownload(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(contractPdfDetailActionsControllerProvider(contract.id).notifier)
        .download();

    if (!context.mounted) return;

    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(
        ContractsFeedback.contractPdfExported,
      );
    } else if (!result.isCancelled) {
      ContractsFeedbackPresenter.showError(
        'Não foi possível exportar o PDF do contrato.',
      );
    }
  }

  Future<void> _handleResend(BuildContext context, WidgetRef ref) async {
    final shared = await ref
        .read(contractPdfDetailActionsControllerProvider(contract.id).notifier)
        .resend();

    if (!context.mounted) return;

    if (shared) {
      ContractsFeedbackPresenter.showSnackBar(
        ContractsFeedback.contractPdfResent,
      );
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPdfError.resendUnavailable,
      );
    }
  }
}

enum _ContractPdfMenuAction { viewPdf, downloadPdf, resendContract }
