import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../quotes/providers/quotes_provider.dart';
import '../quotes/utils/quote_money_display.dart';
import 'financial_feedback.dart';
import 'models/financial_entry_status.dart';
import 'models/financial_entry.dart';
import 'models/financial_flow_kind.dart';
import 'models/financial_receipt.dart';
import 'providers/financial_categories_provider.dart';
import 'providers/financial_entries_provider.dart';
import 'providers/financial_receipts_provider.dart';
import 'receipts/financial_receipt_issue_dialog.dart';
import 'utils/financial_display_formatter.dart';
import 'utils/financial_receipt_date_formatter.dart';

class FinancialEntryDetailScreen extends ConsumerWidget {
  const FinancialEntryDetailScreen({super.key, required this.entryId});

  final String entryId;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final entry = ref.read(financialEntriesProvider.notifier).findById(entryId);
    if (entry == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir lançamento'),
          content: Text(
            'Excluir "${entry.description}"? Esta ação não pode ser desfeita.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('financial_entry_delete_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final result = await ref
        .read(financialEntriesProvider.notifier)
        .deleteEntry(entryId);

    if (!context.mounted) {
      return;
    }

    if (!result.isDeleted) {
      FinancialFeedbackPresenter.showError(
        FinancialFeedbackPresenter.entryDeleteError(result),
      );
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) {
        return;
      }
      context.go(AppRoutes.financial);
      FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.entryDeleted);
    });
  }

  Future<void> _emitReceipt(BuildContext context, WidgetRef ref) async {
    final receipt = await showFinancialReceiptIssueDialog(
      context,
      entryId: entryId,
    );
    if (receipt == null || !context.mounted) {
      return;
    }
    FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.receiptIssued);
    context.push(
      AppRoutes.financialReceiptPreview(
        receipt.id,
        copyNumber: receipt.copyCount,
        issuedAt: receipt.lastIssuedAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(financialEntriesProvider);
    final entry = entriesAsync.value
        ?.where((item) => item.id == entryId)
        .firstOrNull;
    final category = entry == null
        ? null
        : ref
              .watch(financialCategoriesProvider)
              .value
              ?.where((item) => item.id == entry.categoryId)
              .firstOrNull;
    final quote = entry?.quoteId == null
        ? null
        : ref.read(quotesProvider.notifier).findById(entry!.quoteId!);
    final receipts = entry == null
        ? const <FinancialReceipt>[]
        : ref.watch(financialReceiptsProvider).value
                  ?.where((receipt) => receipt.entryId == entry.id)
                  .toList(growable: false) ??
              const <FinancialReceipt>[];

    final canEmitReceipt = entry != null && entry.isIncome;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Detalhe do lançamento',
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        actions: [
          if (entry != null) ...[
            if (canEmitReceipt)
              IconButton(
                key: const Key('financial_entry_receipt_button'),
                icon: const Icon(Icons.request_quote_outlined),
                tooltip: 'Emitir recibo',
                onPressed: () => _emitReceipt(context, ref),
              ),
            IconButton(
              key: const Key('financial_entry_edit_button'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar',
              onPressed: () => context.push(AppRoutes.financialEdit(entryId)),
            ),
            IconButton(
              key: const Key('financial_entry_delete_button'),
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Excluir',
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ],
      ),
      body: entry == null
          ? Center(
              child: Text(
                'Lançamento não encontrado.',
                style: AppTextStyles.bodyLarge,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.description,
                                style: AppTextStyles.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              _DetailRow(
                                label: 'Tipo',
                                value: entry.kind.label,
                                valueColor: entry.kind.color,
                              ),
                              _DetailRow(
                                label: 'Valor',
                                value: FinancialDisplayFormatter.money(
                                  entry.amountCents,
                                ),
                                valueColor: entry.kind.color,
                              ),
                              _DetailRow(
                                label: 'Data',
                                value: FinancialDisplayFormatter.civilDate(
                                  entry.date,
                                ),
                              ),
                              _DetailRow(
                                label: 'Status',
                                value: entry.status.label,
                                valueColor: entry.status.color,
                              ),
                              _DetailRow(
                                label: 'Categoria',
                                value: category?.name ?? '—',
                              ),
                              _DetailRow(
                                label: 'Orçamento',
                                value: quote == null
                                    ? 'Sem vínculo'
                                    : quote.number,
                              ),
                              if (entry.notes != null &&
                                  entry.notes!.trim().isNotEmpty)
                                _DetailRow(
                                  label: 'Observações',
                                  value: entry.notes!,
                                ),
                            ],
                          ),
                        ),
                        if (canEmitReceipt) ...[
                          const SizedBox(height: 16),
                          _ReceiptsPanel(
                            entry: entry,
                            receipts: receipts,
                            onEmit: () => _emitReceipt(context, ref),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Painel de recibos do lançamento: emitir, listar e reabrir documentos.
class _ReceiptsPanel extends ConsumerWidget {
  const _ReceiptsPanel({
    required this.entry,
    required this.receipts,
    required this.onEmit,
  });

  final FinancialEntry entry;
  final List<FinancialReceipt> receipts;
  final VoidCallback onEmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordered = [...receipts]
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));

    return AppCard(
      key: const Key('financial_entry_receipts_panel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.request_quote_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Recibos',
                  style: AppTextStyles.titleMedium.copyWith(fontSize: 15),
                ),
              ),
              TextButton.icon(
                key: const Key('financial_entry_emit_receipt_button'),
                onPressed: onEmit,
                icon: const Icon(Icons.add, size: 16),
                label: Text(receipts.isEmpty ? 'Emitir' : 'Novo recibo'),
              ),
            ],
          ),
          if (receipts.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              entry.status == FinancialEntryStatus.pending
                  ? 'Lançamento pendente: registre o recebimento antes de '
                        'emitir recibo.'
                  : 'Nenhum recibo emitido para este lançamento.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
                fontSize: 12.5,
              ),
            ),
          ] else
            for (final receipt in ordered) ...[
              const Divider(height: 20, color: AppColors.border),
              _ReceiptRow(receipt: receipt),
            ],
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({required this.receipt});

  final FinancialReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final cancelled = receipt.isCancelled;
    return InkWell(
      key: Key('financial_entry_receipt_row_${receipt.id}'),
      onTap: () => context.push(
        AppRoutes.financialReceiptPreview(
          receipt.id,
          copyNumber: receipt.copyCount,
          issuedAt: receipt.lastIssuedAt,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    receipt.number +
                        (receipt.copyCount > 1
                            ? ' · ${receipt.copyCount}ª via'
                            : ' · 1ª via'),
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${QuoteMoneyDisplay.format(receipt.receivedAmountCents)}'
                    '${receipt.isCancelled ? ' · Cancelado' : ''}'
                    '${!receipt.isCancelled && receipt.isPartial ? ' · Saldo ${QuoteMoneyDisplay.format(receipt.remainingAmountCents)}' : ''}'
                    ' · ${FinancialReceiptDateFormatter.shortDate(receipt.issuedDate)}',
                    style: AppTextStyles.caption.copyWith(
                      color: cancelled ? AppColors.error : AppColors.secondaryText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.secondaryText,
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.mutedWhite,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyLarge.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}
