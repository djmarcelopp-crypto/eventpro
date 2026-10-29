import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/module_reader/module_reader.dart';
import '../models/financial_entry.dart';
import '../models/financial_entry_status.dart';
import '../models/financial_flow_kind.dart';
import '../utils/financial_display_formatter.dart';

/// PAISAGEM — ficha ampliada do lançamento financeiro.
///
/// Valor, natureza, status, categoria, vínculo (orçamento/fatura) e observações
/// reais. A movimentação continua sendo a ficha completa do lançamento.
class FinancialEntryReaderPanel extends StatelessWidget {
  const FinancialEntryReaderPanel({
    super.key,
    required this.entry,
    required this.categoryName,
    required this.quoteLabel,
    required this.onOpenDetail,
  });

  final FinancialEntry entry;
  final String categoryName;

  /// Rótulo do orçamento vinculado ('' quando não há vínculo).
  final String quoteLabel;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final notes = entry.notes?.trim();
    final quoteId = entry.quoteId?.trim();
    final invoiceId = entry.invoiceId?.trim();
    final reversesId = entry.reversesEntryId?.trim();

    return ModuleReaderPanel(
      eyebrow: entry.kind.label,
      title: entry.description,
      subtitle: categoryName,
      badge: ModuleReaderBadge(
        label: entry.status.label,
        color: entry.status.color,
      ),
      sections: [
        ModuleReaderSection(
          title: 'Valor',
          child: ModuleReaderStatGrid(
            stats: [
              ModuleReaderStat(
                label: 'Valor',
                value: FinancialDisplayFormatter.money(entry.amountCents),
                emphasis: true,
              ),
              ModuleReaderStat(
                label: 'Data',
                value: FinancialDisplayFormatter.civilDate(entry.date),
              ),
              ModuleReaderStat(
                label: 'Natureza',
                value: entry.kind.label,
              ),
            ],
          ),
        ),
        ModuleReaderSection(
          title: 'Detalhe',
          child: Column(
            children: [
              ModuleReaderRow(label: 'Categoria', value: categoryName),
              ModuleReaderRow(label: 'Status', value: entry.status.label),
              if (entry.paidAt != null)
                ModuleReaderRow(
                  label: 'Pago em',
                  value: FinancialDisplayFormatter.civilDate(entry.paidAt!),
                ),
              ModuleReaderRow(
                label: 'Lançado em',
                value: FinancialDisplayFormatter.civilDate(entry.createdAt),
              ),
            ],
          ),
        ),
        if (quoteId != null || invoiceId != null || reversesId != null)
          ModuleReaderSection(
            title: 'Vínculos',
            child: Column(
              children: [
                if (quoteLabel.isNotEmpty)
                  ModuleReaderRow(label: 'Orçamento', value: quoteLabel),
                if (invoiceId != null)
                  ModuleReaderRow(label: 'Fatura', value: invoiceId),
                if (reversesId != null)
                  ModuleReaderRow(
                    label: 'Estorno de',
                    value: reversesId,
                  ),
              ],
            ),
          ),
        if (notes != null && notes.isNotEmpty)
          ModuleReaderSection(
            title: 'Observações',
            child: Text(
              notes,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.mutedWhite,
                height: 1.5,
              ),
            ),
          ),
      ],
      actions: [
        ModuleReaderAction(
          label: 'Abrir lançamento',
          icon: Icons.open_in_new_rounded,
          primary: true,
          onPressed: onOpenDetail,
        ),
      ],
    );
  }
}
