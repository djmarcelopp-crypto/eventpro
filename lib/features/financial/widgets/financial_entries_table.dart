import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_entry.dart';
import '../models/financial_entry_status.dart';
import '../models/financial_flow_kind.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_palette.dart';

/// "Últimos lançamentos" as a table, following the approved reference:
/// DATA · DESCRIÇÃO · CATEGORIA · STATUS · VALOR.
///
/// Row widgets keep the `financial_entry_item_<id>` key so navigation and the
/// existing tests keep working regardless of the presentation used.
class FinancialEntriesTable extends StatelessWidget {
  const FinancialEntriesTable({
    super.key,
    required this.entries,
    required this.categoryNameFor,
    required this.onEntryTap,
    this.onReceiptTap,
    this.entryIdsWithReceipt = const {},
  });

  final List<FinancialEntry> entries;
  final String? Function(FinancialEntry entry) categoryNameFor;
  final ValueChanged<FinancialEntry> onEntryTap;

  /// Atalho de recibo por linha. Quando nulo, a coluna de ação não aparece —
  /// a tabela continua idêntica para quem não usa recibos.
  final ValueChanged<FinancialEntry>? onReceiptTap;

  /// Linhas que já possuem recibo (o ícone fica preenchido).
  final Set<String> entryIdsWithReceipt;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('financial_entries_table'),
      decoration: BoxDecoration(
        color: FinancialPalette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FinancialPalette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TableHeader(
            showReceiptAction:
                onReceiptTap != null &&
                entries.any((entry) => entry.isIncome),
          ),
          for (var i = 0; i < entries.length; i++) ...[
            Divider(height: 1, thickness: 1, color: FinancialPalette.divider),
            _TableRow(
              key: Key('financial_entry_item_${entries[i].id}'),
              entry: entries[i],
              categoryName: categoryNameFor(entries[i]),
              onTap: () => onEntryTap(entries[i]),
              onReceiptTap: (onReceiptTap == null || !entries[i].isIncome)
                  ? null
                  : () => onReceiptTap!(entries[i]),
              hasReceipt: entryIdsWithReceipt.contains(entries[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.showReceiptAction});

  final bool showReceiptAction;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 9.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.3,
      color: FinancialPalette.textTertiary,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      color: FinancialPalette.cardRaised,
      child: Row(
        children: [
          Expanded(flex: 26, child: Text('DATA', style: style)),
          Expanded(flex: 40, child: Text('DESCRIÇÃO', style: style)),
          Expanded(flex: 26, child: Text('CATEGORIA', style: style)),
          Expanded(flex: 18, child: Text('STATUS', style: style)),
          Expanded(
            flex: 22,
            child: Text('VALOR', style: style, textAlign: TextAlign.right),
          ),
          if (showReceiptAction) const SizedBox(width: 32),
        ],
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    super.key,
    required this.entry,
    required this.categoryName,
    required this.onTap,
    this.onReceiptTap,
    this.hasReceipt = false,
  });

  final FinancialEntry entry;
  final String? categoryName;
  final VoidCallback onTap;
  final VoidCallback? onReceiptTap;
  final bool hasReceipt;

  @override
  Widget build(BuildContext context) {
    final kindColor = entry.kind.color;
    final amountPrefix = entry.isIncome ? '+' : '−';
    final category = (categoryName ?? '').trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            children: [
              Expanded(
                flex: 26,
                child: Text(
                  _dateLabel(entry.date),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: FinancialPalette.textSecondary,
                    fontSize: 11.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 40,
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: kindColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.description,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: FinancialPalette.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 26,
                child: Text(
                  category.isEmpty ? '—' : category,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: kindColor,
                    fontSize: 11.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 18,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _StatusPill(status: entry.status),
                ),
              ),
              Expanded(
                flex: 22,
                child: Text(
                  '$amountPrefix${FinancialDisplayFormatter.money(entry.amountCents)}',
                  textAlign: TextAlign.right,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: kindColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onReceiptTap != null)
                SizedBox(
                  width: 32,
                  child: Tooltip(
                    message: hasReceipt
                        ? 'Ver recibo'
                        : 'Emitir recibo',
                    child: InkWell(
                      key: Key('financial_entry_receipt_action_${entry.id}'),
                      onTap: onReceiptTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          hasReceipt
                              ? Icons.request_quote
                              : Icons.request_quote_outlined,
                          size: 15,
                          color: hasReceipt
                              ? FinancialPalette.gold
                              : FinancialPalette.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// `dd/MM/yyyy` plus the time only when the entry actually carries one.
  static String _dateLabel(DateTime date) {
    final civil = FinancialDisplayFormatter.civilDate(date);
    if (date.hour == 0 && date.minute == 0) {
      return civil;
    }
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$civil · $hour:$minute';
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final FinancialEntryStatus status;

  @override
  Widget build(BuildContext context) {
    final color = status == FinancialEntryStatus.paid
        ? FinancialPalette.income
        : FinancialPalette.pending;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        status.label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
