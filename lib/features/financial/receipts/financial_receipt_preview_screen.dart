import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../financial_feedback.dart';
import '../models/financial_receipt.dart';
import '../providers/financial_receipts_provider.dart';
import '../utils/financial_receipt_date_formatter.dart';
import '../widgets/financial_palette.dart';
import 'pdf/providers/financial_receipt_pdf_providers.dart';
import 'providers/financial_receipt_pdf_preview_provider.dart';
import 'providers/financial_receipt_pdf_preview_state.dart';

/// Pré-visualização do PDF REAL do recibo, com as ações de saída do documento.
///
/// A tela não emite, não altera e não cancela nada por si só: emitir e cancelar
/// vivem no fluxo do lançamento/histórico; aqui apenas se visualiza, salva,
/// compartilha e imprime o documento já existente.
class FinancialReceiptPreviewScreen extends ConsumerStatefulWidget {
  const FinancialReceiptPreviewScreen({
    super.key,
    required this.receiptId,
    this.copyNumber,
    this.issuedAt,
  });

  final String receiptId;

  /// Quando informados, reabrem uma via específica do histórico (ex.: a 2ª via
  /// emitida dia 12) em vez da emissão mais recente.
  final int? copyNumber;
  final DateTime? issuedAt;

  @override
  ConsumerState<FinancialReceiptPreviewScreen> createState() =>
      _FinancialReceiptPreviewScreenState();
}

class _FinancialReceiptPreviewScreenState
    extends ConsumerState<FinancialReceiptPreviewScreen> {
  var _busy = false;

  FinancialReceiptPreviewRequest get _request => FinancialReceiptPreviewRequest(
    receiptId: widget.receiptId,
    copyNumber: widget.copyNumber,
    issuedAt: widget.issuedAt,
  );

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(financialReceiptPdfPreviewProvider(_request));
    final receipt = ref
        .watch(financialReceiptsProvider)
        .value
        ?.where((item) => item.id == widget.receiptId)
        .firstOrNull;

    return Scaffold(
      key: const Key('financial_receipt_preview_screen'),
      backgroundColor: FinancialPalette.background,
      appBar: AppBar(
        backgroundColor: FinancialPalette.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => context.pop(),
        ),
        title: Text(
          receipt == null ? 'Recibo' : 'Recibo ${receipt.number}',
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 18),
        ),
      ),
      body: asyncState.when(
        loading: () => const Center(
          key: Key('financial_receipt_preview_loading'),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (error, stack) => const _MessageState(
          key: Key('financial_receipt_preview_error'),
          message: 'Não foi possível gerar o PDF do recibo.',
        ),
        data: (state) => switch (state) {
          FinancialReceiptPdfPreviewNotFound() => const _MessageState(
            key: Key('financial_receipt_preview_not_found'),
            message: 'Recibo não encontrado.',
          ),
          FinancialReceiptPdfPreviewFailed(:final message) => _MessageState(
            key: const Key('financial_receipt_preview_failed'),
            message: message,
          ),
          FinancialReceiptPdfPreviewReady() => _ReadyBody(
            state: state,
            busy: _busy,
            onSave: _handleSave,
            onShare: _handleShare,
            onPrint: _handlePrint,
            onSecondCopy: _handleSecondCopy,
          ),
        },
      ),
    );
  }

  Future<void> _handleSave(FinancialReceiptPdfPreviewReady ready) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(financialReceiptPdfExportServiceProvider)
          .save(bytes: ready.bytes, filename: ready.filename);
      if (!mounted) {
        return;
      }
      if (result.isSuccess) {
        FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.receiptSaved);
      } else if (!result.isCancelled) {
        FinancialFeedbackPresenter.showError(
          result.errorMessage ?? 'Não foi possível salvar o PDF do recibo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _handleShare(FinancialReceiptPdfPreviewReady ready) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final shared = await ref
          .read(financialReceiptPdfShareServiceProvider)
          .share(
            bytes: ready.bytes,
            filename: ready.filename,
            subject: 'Recibo ${ready.receipt.number}',
            body:
                'Segue o recibo ${ready.receipt.number} referente ao pagamento '
                'recebido.',
          );
      if (!mounted) {
        return;
      }
      if (shared) {
        FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.receiptShared);
      } else {
        FinancialFeedbackPresenter.showError(
          'Não foi possível compartilhar o recibo neste dispositivo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _handlePrint(FinancialReceiptPdfPreviewReady ready) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final printed = await ref
          .read(financialReceiptPdfPrintServiceProvider)
          .print(bytes: ready.bytes, filename: ready.filename);
      if (!mounted) {
        return;
      }
      if (!printed) {
        FinancialFeedbackPresenter.showError(
          'Não foi possível enviar o recibo para impressão.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _handleSecondCopy() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(financialReceiptsProvider.notifier)
          .issueCopy(widget.receiptId);
      if (!mounted) {
        return;
      }
      if (!result.isSuccess) {
        FinancialFeedbackPresenter.showError(
          result.errors.isEmpty
              ? 'Não foi possível emitir a segunda via.'
              : result.errors.first,
        );
        return;
      }
      FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.receiptIssued);
      final updated = result.receipt;
      if (updated != null) {
        context.pushReplacement(
          '/financial/receipts/${updated.id}'
          '?via=${updated.copyCount}'
          '&emitida=${updated.lastIssuedAt.toUtc().toIso8601String()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}

class _ReadyBody extends StatelessWidget {
  const _ReadyBody({
    required this.state,
    required this.busy,
    required this.onSave,
    required this.onShare,
    required this.onPrint,
    required this.onSecondCopy,
  });

  final FinancialReceiptPdfPreviewReady state;
  final bool busy;
  final ValueChanged<FinancialReceiptPdfPreviewReady> onSave;
  final ValueChanged<FinancialReceiptPdfPreviewReady> onShare;
  final ValueChanged<FinancialReceiptPdfPreviewReady> onPrint;
  final VoidCallback onSecondCopy;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _statusBar(state.receipt),
        Expanded(
          child: PdfPreview(
            key: const Key('financial_receipt_pdf_preview'),
            build: (_) async => state.bytes,
            pdfFileName: state.filename,
            allowPrinting: false,
            allowSharing: false,
            useActions: false,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            scrollViewDecoration: const BoxDecoration(
              color: FinancialPalette.background,
            ),
            pdfPreviewPageDecoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.45),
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
        _actionsBar(context),
      ],
    );
  }

  Widget _statusBar(FinancialReceipt r) {
    final cancelled = r.isCancelled;
    final partial = r.isPartial && !cancelled;
    final message = cancelled
        ? 'Documento cancelado em '
              '${r.cancelledAt == null ? '—' : FinancialReceiptDateFormatter.dateTime(r.cancelledAt!)}'
              '${r.cancelReason == null ? '' : ' · ${r.cancelReason}'}'
        : partial
        ? 'Pagamento parcial — ${state.copyNumber}ª via do mesmo recibo. '
              'Saldo restante em aberto.'
        : 'Quitação integral do valor recebido. ${state.copyNumber}ª via do '
              'mesmo recibo.';

    return Container(
      key: const Key('financial_receipt_preview_status'),
      width: double.infinity,
      color: FinancialPalette.card,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(
            cancelled
                ? Icons.block
                : (partial ? Icons.pie_chart_outline : Icons.verified_outlined),
            size: 18,
            color: cancelled
                ? AppColors.error
                : (partial ? FinancialPalette.pending : AppColors.success),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.caption.copyWith(
                color: FinancialPalette.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionsBar(BuildContext context) {
    final canIssueCopy = !state.receipt.isCancelled;

    return Container(
      key: const Key('financial_receipt_preview_actions'),
      decoration: const BoxDecoration(
        color: FinancialPalette.card,
        border: Border(top: BorderSide(color: Color(0xFF22262A))),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('financial_receipt_print_button'),
                      onPressed: busy ? null : () => onPrint(state),
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: const Text('Imprimir'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('financial_receipt_share_button'),
                      onPressed: busy ? null : () => onShare(state),
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: const Text('Compartilhar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (canIssueCopy) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('financial_receipt_second_copy_button'),
                        onPressed: busy ? null : onSecondCopy,
                        icon: const Icon(Icons.copy_all_outlined, size: 18),
                        label: const Text('2ª via'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('financial_receipt_save_button'),
                      onPressed: busy ? null : () => onSave(state),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: FinancialPalette.background,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Salvar PDF'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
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
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyLarge.copyWith(
            color: FinancialPalette.textSecondary,
          ),
        ),
      ),
    );
  }
}
