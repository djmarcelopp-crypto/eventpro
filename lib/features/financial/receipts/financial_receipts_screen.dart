import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/feedback/app_empty_state.dart';
import '../financial_feedback.dart';
import '../../quotes/utils/quote_money_display.dart';
import '../models/financial_receipt.dart';
import '../models/financial_receipt_issue.dart';
import '../providers/financial_receipts_provider.dart';
import '../utils/financial_receipt_date_formatter.dart';
import '../widgets/financial_page_header.dart';
import '../widgets/financial_palette.dart';

/// Histórico de recibos emitidos.
///
/// Mostra TODOS os documentos, inclusive cancelados (o Financeiro não apaga
/// histórico). Cada linha identifica o número único, o pagador, o valor
/// recebido, a data de emissão e quantas vias já foram emitidas.
class FinancialReceiptsScreen extends ConsumerStatefulWidget {
  const FinancialReceiptsScreen({super.key});

  @override
  ConsumerState<FinancialReceiptsScreen> createState() =>
      _FinancialReceiptsScreenState();
}

enum _ReceiptFilter { all, issued, cancelled }

class _FinancialReceiptsScreenState
    extends ConsumerState<FinancialReceiptsScreen> {
  var _filter = _ReceiptFilter.all;

  @override
  Widget build(BuildContext context) {
    final receiptsAsync = ref.watch(financialReceiptsProvider);
    final receipts = receiptsAsync.value ?? const <FinancialReceipt>[];

    final filtered = switch (_filter) {
      _ReceiptFilter.all => receipts,
      _ReceiptFilter.issued => receipts
          .where((receipt) => !receipt.isCancelled)
          .toList(growable: false),
      _ReceiptFilter.cancelled => receipts
          .where((receipt) => receipt.isCancelled)
          .toList(growable: false),
    };

    final ordered = [...filtered]
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));

    return Scaffold(
      key: const Key('financial_receipts_screen'),
      backgroundColor: FinancialPalette.background,
      appBar: FinancialPageHeader(
        count: receipts.length,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.financial);
          }
        },
        onNewEntry: () => context.go(AppRoutes.financial),
      ),
      body: receiptsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (error, stack) => Center(
          child: Text(
            'Não foi possível carregar os recibos.',
            style: AppTextStyles.bodyLarge,
          ),
        ),
        data: (_) => DecoratedBox(
          decoration: const BoxDecoration(
            gradient: FinancialPalette.pageGradient,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
            children: [
              Text(
                'RECIBOS EMITIDOS',
                style: AppTextStyles.caption.copyWith(
                  color: FinancialPalette.gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Documentos de pagamento. Não são nota fiscal e não alteram '
                'os lançamentos.',
                style: AppTextStyles.caption.copyWith(
                  color: FinancialPalette.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in _ReceiptFilter.values)
                    ChoiceChip(
                      key: Key('financial_receipts_filter_${option.name}'),
                      label: Text(_filterLabel(option)),
                      selected: _filter == option,
                      onSelected: (_) => setState(() => _filter = option),
                      backgroundColor: FinancialPalette.card,
                      selectedColor: FinancialPalette.gold,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: _filter == option
                            ? FinancialPalette.background
                            : FinancialPalette.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (ordered.isEmpty)
                AppEmptyState(
                  key: const Key('financial_receipts_empty'),
                  icon: Icons.receipt_long_outlined,
                  title: receipts.isEmpty
                      ? 'Nenhum recibo emitido'
                      : 'Nenhum recibo neste filtro',
                  message: receipts.isEmpty
                      ? 'Abra um lançamento de receita pago e use '
                            '"Emitir recibo" para gerar o documento.'
                      : 'Ajuste o filtro para ver outros recibos.',
                )
              else
                for (final receipt in ordered) ...[
                  _ReceiptCard(
                    receipt: receipt,
                    onOpen: () => _openPreview(receipt),
                    onShowIssues: () => _showIssues(receipt),
                    onSecondCopy: () => _issueCopy(receipt),
                    onCancel: () => _cancel(receipt),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }

  String _filterLabel(_ReceiptFilter option) {
    return switch (option) {
      _ReceiptFilter.all => 'Todos',
      _ReceiptFilter.issued => 'Emitidos',
      _ReceiptFilter.cancelled => 'Cancelados',
    };
  }

  void _openPreview(FinancialReceipt receipt) {
    context.push(
      AppRoutes.financialReceiptPreview(
        receipt.id,
        copyNumber: receipt.copyCount,
        issuedAt: receipt.lastIssuedAt,
      ),
    );
  }

  Future<void> _issueCopy(FinancialReceipt receipt) async {
    final result = await ref
        .read(financialReceiptsProvider.notifier)
        .issueCopy(receipt.id);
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
      _openPreview(updated);
    }
  }

  Future<void> _cancel(FinancialReceipt receipt) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _CancelReceiptDialog(receipt: receipt),
    );
    if (reason == null || !mounted) {
      return;
    }

    final result = await ref
        .read(financialReceiptsProvider.notifier)
        .cancel(receipt.id, reason: reason);
    if (!mounted) {
      return;
    }
    if (!result.isSuccess) {
      FinancialFeedbackPresenter.showError(
        result.errors.isEmpty
            ? 'Não foi possível cancelar o recibo.'
            : result.errors.first,
      );
      return;
    }
    FinancialFeedbackPresenter.showSnackBar(
      FinancialFeedback.receiptCancelled,
    );
  }

  Future<void> _showIssues(FinancialReceipt receipt) async {
    final issues = await ref
        .read(financialReceiptsProvider.notifier)
        .issues(receipt.id);
    if (!mounted) {
      return;
    }
    final selected = await showDialog<FinancialReceiptIssue>(
      context: context,
      builder: (dialogContext) =>
          _IssuesDialog(receipt: receipt, issues: issues),
    );
    if (selected == null || !mounted) {
      return;
    }
    context.push(
      AppRoutes.financialReceiptPreview(
        receipt.id,
        copyNumber: selected.copyNumber,
        issuedAt: selected.issuedAt,
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.receipt,
    required this.onOpen,
    required this.onShowIssues,
    required this.onSecondCopy,
    required this.onCancel,
  });

  final FinancialReceipt receipt;
  final VoidCallback onOpen;
  final VoidCallback onShowIssues;
  final VoidCallback onSecondCopy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final cancelled = receipt.isCancelled;
    final accent = cancelled ? AppColors.error : FinancialPalette.gold;

    return AppCard(
      key: Key('financial_receipt_card_${receipt.id}'),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 62,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          receipt.number,
                          style: AppTextStyles.titleMedium.copyWith(
                            fontSize: 14,
                            color: FinancialPalette.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _chip(
                          cancelled ? 'Cancelado' : 'Emitido',
                          cancelled ? AppColors.error : AppColors.success,
                        ),
                        if (receipt.copyCount > 1) ...[
                          const SizedBox(width: 6),
                          _chip('${receipt.copyCount}ª via', FinancialPalette.gold),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      receipt.payerName,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontSize: 12.5,
                        color: FinancialPalette.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        receipt.serviceDescription,
                        if (receipt.isPartial)
                          'Saldo ${QuoteMoneyDisplay.format(receipt.remainingAmountCents)}'
                        else
                          'Quitação integral',
                        FinancialReceiptDateFormatter.shortDate(
                          receipt.issuedDate,
                        ),
                      ].join(' · '),
                      style: AppTextStyles.caption.copyWith(
                        color: FinancialPalette.textSecondary,
                        fontSize: 11.5,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    QuoteMoneyDisplay.format(receipt.receivedAmountCents),
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: cancelled
                          ? FinancialPalette.textTertiary
                          : AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('financial_receipt_issues_${receipt.id}'),
                        tooltip: 'Vias emitidas',
                        iconSize: 18,
                        color: FinancialPalette.textSecondary,
                        onPressed: onShowIssues,
                        icon: const Icon(Icons.history),
                      ),
                      PopupMenuButton<String>(
                        key: Key('financial_receipt_menu_${receipt.id}'),
                        icon: Icon(
                          Icons.more_vert,
                          size: 18,
                          color: FinancialPalette.textSecondary,
                        ),
                        onSelected: (value) {
                          if (value == 'copy') {
                            onSecondCopy();
                          } else if (value == 'cancel') {
                            onCancel();
                          }
                        },
                        itemBuilder: (menuContext) => [
                          PopupMenuItem(
                            value: 'copy',
                            enabled: !cancelled,
                            child: const Text('Emitir nova via'),
                          ),
                          PopupMenuItem(
                            value: 'cancel',
                            enabled: !cancelled,
                            child: const Text('Cancelar recibo'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _IssuesDialog extends StatelessWidget {
  const _IssuesDialog({required this.receipt, required this.issues});

  final FinancialReceipt receipt;
  final List<FinancialReceiptIssue> issues;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('financial_receipt_issues_dialog'),
      backgroundColor: FinancialPalette.card,
      title: Text(
        'Vias do recibo ${receipt.number}',
        style: AppTextStyles.titleMedium.copyWith(fontSize: 16),
      ),
      content: SizedBox(
        width: 380,
        child: issues.isEmpty
            ? const Text('Nenhuma via registrada.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final issue in issues)
                    ListTile(
                      key: Key('financial_receipt_issue_${issue.id}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.description_outlined,
                        size: 18,
                        color: FinancialPalette.gold,
                      ),
                      title: Text(
                        issue.label,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        FinancialReceiptDateFormatter.dateTime(issue.issuedAt),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onTap: () => Navigator.of(context).pop(issue),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}

class _CancelReceiptDialog extends StatefulWidget {
  const _CancelReceiptDialog({required this.receipt});

  final FinancialReceipt receipt;

  @override
  State<_CancelReceiptDialog> createState() => _CancelReceiptDialogState();
}

class _CancelReceiptDialogState extends State<_CancelReceiptDialog> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('financial_receipt_cancel_dialog'),
      backgroundColor: FinancialPalette.card,
      title: Text(
        'Cancelar recibo ${widget.receipt.number}',
        style: AppTextStyles.titleMedium.copyWith(fontSize: 16),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'O recibo não é apagado: fica no histórico com o motivo e a data '
            'do cancelamento, e a reimpressão sai marcada como cancelada.',
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('financial_receipt_cancel_reason'),
            controller: _reasonController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Motivo'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Voltar'),
        ),
        TextButton(
          key: const Key('financial_receipt_cancel_confirm'),
          onPressed: () {
            final reason = _reasonController.text.trim();
            if (reason.isEmpty) {
              return;
            }
            Navigator.of(context).pop(reason);
          },
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Cancelar recibo'),
        ),
      ],
    );
  }
}
