import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import 'contracts_feedback.dart';
import 'pdf/models/contract_pdf_export_result.dart';
import 'pdf/models/contract_pdf_preview_state.dart';
import 'pdf/providers/contract_pdf_preview_controller.dart';

/// PRÉ-VISUALIZAÇÃO do PDF do contrato.
///
/// Gera o MESMO documento real da geração final (Contract + dados vinculados
/// + ContractClauses persistidas). Nenhum conteúdo paralelo ou mock. As
/// alterações devem estar salvas antes de abrir esta tela.
///
/// O botão [GERAR PDF FINAL] exporta o documento, persiste `filePath` no
/// contrato e abre o arquivo no visualizador padrão.
class ContractPdfPreviewScreen extends ConsumerWidget {
  const ContractPdfPreviewScreen({super.key, required this.contractId});

  final String contractId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      contractPdfPreviewControllerProvider(contractId),
    );

    return Scaffold(
      key: const Key('contract_pdf_preview_screen'),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'PRÉ-VISUALIZAÇÃO DO CONTRATO',
          style: TextStyle(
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
      body: _buildBody(context, ref, state),
      bottomNavigationBar: _buildExportBar(context, ref, state),
    );
  }

  Widget? _buildExportBar(
    BuildContext context,
    WidgetRef ref,
    ContractPdfPreviewState state,
  ) {
    if (state is! ContractPdfPreviewReady) {
      return null;
    }

    return Container(
      key: const Key('contract_pdf_export_bar'),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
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
                  label: state.isExporting
                      ? 'Gerando PDF…'
                      : 'Gerar PDF final',
                  isLoading: state.isExporting,
                  onPressed: state.isExporting
                      ? null
                      : () => _handleExport(context, ref),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    ContractPdfPreviewState state,
  ) {
    return switch (state) {
      ContractPdfPreviewLoading() => const Center(
        key: Key('contract_pdf_preview_loading'),
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      ContractPdfPreviewNotFound() => const _MessageState(
        key: Key('contract_pdf_preview_not_found'),
        message: 'Contrato não encontrado.',
      ),
      ContractPdfPreviewError() => const _MessageState(
        key: Key('contract_pdf_preview_error'),
        message: 'Não foi possível gerar a pré-visualização do PDF.',
      ),
      ContractPdfPreviewReady(:final bytes, :final filename) => Column(
        children: [
          Container(
            key: const Key('contract_pdf_preview_hint'),
            width: double.infinity,
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: const Row(
              children: [
                AppIcon(
                  AppIconGlyph.info,
                  size: 18,
                  color: AppColors.mutedWhite,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pré-visualização gerada com os dados atuais do contrato. '
                    'Cláusulas, observações e dados do orçamento são '
                    'exatamente os persistidos.',
                    style: TextStyle(
                      color: AppColors.mutedWhite,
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
