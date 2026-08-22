import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../state/quote_form_state.dart';
import '../utils/quote_money_display.dart';

class QuoteFinancialSummary extends StatelessWidget {
  const QuoteFinancialSummary({
    super.key,
    required this.summary,
    this.paymentTerms,
    this.notes,
    this.showFreightOnlyWhenPresent = false,
  });

  final QuoteFinancialSummaryData summary;

  /// Condições comerciais do orçamento (exibidas somente quando preenchidas).
  final String? paymentTerms;

  /// Observações públicas para o cliente (exibidas somente quando preenchidas).
  final String? notes;

  /// Quando true, a linha de frete é omitida se o valor for zero
  /// (usado no detalhe do orçamento; o formulário mantém a linha visível).
  final bool showFreightOnlyWhenPresent;

  @override
  Widget build(BuildContext context) {
    final resolvedPaymentTerms = paymentTerms?.trim();
    final resolvedNotes = notes?.trim();
    final hasPaymentTerms =
        resolvedPaymentTerms != null && resolvedPaymentTerms.isNotEmpty;
    final hasNotes = resolvedNotes != null && resolvedNotes.isNotEmpty;
    final showFreight = summary.freightCents != 0 || !showFreightOnlyWhenPresent;

    return AppCard(
      key: const Key('quote_financial_summary'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(title: 'Resumo financeiro'),
          const SizedBox(height: 16),
          _SummaryRow(
            key: const Key('quote_summary_subtotal'),
            label: 'Subtotal',
            value: QuoteMoneyDisplay.format(summary.subtotalCents),
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            key: const Key('quote_summary_discount'),
            label: 'Desconto',
            value: QuoteMoneyDisplay.format(summary.discountCents),
          ),
          if (showFreight) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              key: const Key('quote_summary_freight'),
              label: 'Frete',
              value: QuoteMoneyDisplay.format(summary.freightCents),
            ),
          ],
          if (hasPaymentTerms) ...[
            const Divider(height: 24, color: AppColors.border),
            Text(
              'CONDIÇÕES COMERCIAIS',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              resolvedPaymentTerms,
              style: AppTextStyles.bodyMedium,
            ),
          ],
          if (hasNotes) ...[
            const Divider(height: 24, color: AppColors.border),
            Text(
              'OBSERVAÇÕES PARA O CLIENTE',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              resolvedNotes,
              style: AppTextStyles.bodyMedium,
            ),
          ],
          const Divider(height: 24, color: AppColors.border),
          _SummaryRow(
            key: const Key('quote_summary_total'),
            label: 'Total',
            value: QuoteMoneyDisplay.format(summary.totalCents),
            emphasized: true,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = emphasized
        ? AppTextStyles.titleMedium.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          )
        : AppTextStyles.bodyLarge;

    if (!emphasized) {
      return Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium,
            ),
          ),
          Text(
            value,
            style: style,
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: style,
          ),
        ],
      ),
    );
  }
}
