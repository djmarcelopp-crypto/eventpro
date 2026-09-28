import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import 'contracts_feedback.dart';
import 'pdf/models/contract_pdf_preview_state.dart';
import 'pdf/providers/contract_pdf_preview_controller.dart';
import 'pdf/utils/contract_pdf_file_persistence.dart';
import 'providers/contract_provider.dart';

/// VISUALIZAÇÃO do PDF do contrato.
///
/// Gera o MESMO documento real da geração final (Contract + dados vinculados
/// + ContractClauses persistidas + fotografia congelada do evento). Nenhum
/// conteúdo paralelo ou mock. As alterações devem estar salvas antes de abrir
/// esta tela.
///
/// O documento é renderizado EM MEMÓRIA a partir da fotografia congelada
/// ([ContractEventSnapshot]) — não depende de nenhum arquivo externo em disco,
/// o que garante a visualização em contrato congelado (`sent`/`signed`) mesmo
/// sob o sandbox do macOS.
///
/// Ações:
/// - Contrato EDITÁVEL (`draft`/`generated`): "Voltar e ajustar" + "Gerar PDF
///   final" (exporta e registra `filePath` — comportamento homologado).
/// - Contrato CONGELADO (`sent`/`signed`/`cancelled`/`expired`): "Baixar PDF" +
///   "Reenviar contrato". Nenhum write no banco: apenas consulta e distribuição.
class ContractPdfPreviewScreen extends ConsumerWidget {
  const ContractPdfPreviewScreen({super.key, required this.contractId});

  final String contractId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(contractPdfPreviewControllerProvider(contractId));
    final contract = ref
        .watch(contractProvider)
        .value
        ?.where((item) => item.id == contractId)
        .firstOrNull;
    final frozen =
        contract != null &&
        !ContractPdfFilePersistence.allowsFilePathWrite(contract);

    return Scaffold(
      key: const Key('contract_pdf_preview_screen'),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          frozen
              ? 'CONTRATO CONGELADO'
              : 'PRÉ-VISUALIZAÇÃO DO CONTRATO',
          style: const TextStyle(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            fontSize: 16,
          ),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      backgroundColor: AppColors.background,
      body: _buildBody(context, ref, state, frozen: frozen),
      bottomNavigationBar: _buildActionsBar(
        context,
        ref,
        state,
        frozen: frozen,
      ),
    );
  }

  Widget? _buildActionsBar(
    BuildContext context,
    WidgetRef ref,
    ContractPdfPreviewState state, {
    required bool frozen,
  }) {
    if (state is! ContractPdfPreviewReady) return null;
    final busy = state.busy;

    return Container(
      key: const Key('contract_pdf_export_bar'),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: frozen
              ? _buildFrozenActions(context, ref, busy)
              : _buildEditableActions(context, ref, state, busy),
        ),
      ),
    );
  }

  /// Contrato editável: ajustar cláusulas e gerar o PDF final.
  Widget _buildEditableActions(
    BuildContext context,
    WidgetRef ref,
    ContractPdfPreviewReady state,
    bool busy,
  ) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('contract_pdf_preview_back_editor'),
            onPressed: () => Navigator.maybePop(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mutedWhite,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const AppIcon(
              AppIconGlyph.edit,
              size: 18,
              color: AppColors.mutedWhite,
            ),
            label: const Text('Voltar e ajustar'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: PrimaryButton(
            key: const Key('contract_pdf_generate_final'),
            label: state.isExporting ? 'Gerando PDF…' : 'Gerar PDF final',
            isLoading: state.isExporting,
            onPressed: busy ? null : () => _handleExport(context, ref),
          ),
        ),
      ],
    );
  }

  /// Contrato congelado: documento histórico — baixar e reenviar.
  Widget _buildFrozenActions(
    BuildContext context,
    WidgetRef ref,
    bool busy,
  ) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('contract_pdf_preview_download'),
            onPressed: busy ? null : () => _handleExport(context, ref),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mutedWhite,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const AppIcon(
              AppIconGlyph.pdf,
              size: 18,
              color: AppColors.mutedWhite,
            ),
            label: const Text('Baixar PDF'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: PrimaryButton(
            key: const Key('contract_pdf_resend'),
            label: 'Reenviar contrato',
            isLoading: busy,
            onPressed: busy ? null : () => _handleResend(context, ref),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    ContractPdfPreviewState state, {
    required bool frozen,
  }) {
    return switch (state) {
      ContractPdfPreviewLoading() => const Center(
        key: Key('contract_pdf_preview_loading'),
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      ContractPdfPreviewNotFound() => const _MessageState(
        key: Key('contract_pdf_preview_not_found'),
        message: 'Contrato não encontrado.',
      ),
      ContractPdfPreviewMissingSnapshot() => const _MessageState(
        key: Key('contract_pdf_preview_missing_snapshot'),
        message:
            'Este contrato não possui a fotografia congelada do evento '
            '(ContractEventSnapshot). O documento histórico não pode ser '
            'reconstruído a partir do orçamento atual.',
      ),
      ContractPdfPreviewError() => const _MessageState(
        key: Key('contract_pdf_preview_error'),
        message: 'Não foi possível gerar o PDF do contrato.',
      ),
      ContractPdfPreviewReady(:final bytes, :final filename) => Column(
        children: [
          Container(
            key: const Key('contract_pdf_preview_hint'),
            width: double.infinity,
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                AppIcon(
                  frozen ? AppIconGlyph.lock : AppIconGlyph.info,
                  size: 18,
                  color: frozen ? AppColors.success : AppColors.mutedWhite,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    frozen
                        ? 'Documento congelado — visualização somente leitura. '
                              'O conteúdo é exatamente o congelado na criação '
                              'do contrato.'
                        : 'Pré-visualização gerada com os dados atuais do '
                              'contrato. Cláusulas, observações e dados do '
                              'orçamento são exatamente os persistidos.',
                    style: TextStyle(
                      color: frozen ? AppColors.success : AppColors.mutedWhite,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PdfPreview(
              key: const Key('contract_pdf_preview'),
              build: (_) async => bytes,
              pdfFileName: filename,
              allowPrinting: false,
              allowSharing: false,
              useActions: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              scrollViewDecoration: const BoxDecoration(
                color: AppColors.background,
              ),
              pdfPreviewPageDecoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.45),
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              previewPageMargin: const EdgeInsets.symmetric(
                horizontal: 28,
                vertical: 20,
              ),
            ),
          ),
        ],
      ),
    };
  }

  Future<void> _handleExport(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(
      contractPdfPreviewControllerProvider(contractId).notifier,
    );

    // Garante que o PDF esteja atualizado com os dados persistidos.
    await controller.regeneratePdf();
    if (!context.mounted) return;

    final result = await controller.exportPdf();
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

  /// Reenvia o MESMO contrato ao cliente pelo compartilhamento nativo.
  Future<void> _handleResend(BuildContext context, WidgetRef ref) async {
    final shared = await ref
        .read(contractPdfPreviewControllerProvider(contractId).notifier)
        .sharePdf();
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

class _MessageState extends StatelessWidget {
  const _MessageState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              style: AppTextStyles.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Voltar',
              onPressed: () => Navigator.maybePop(context),
            ),
          ],
        ),
      ),
    );
  }
}
