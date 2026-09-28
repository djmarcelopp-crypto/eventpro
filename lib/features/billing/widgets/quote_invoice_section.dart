import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Compact entry row for invoicing, rendered inside the grouped
/// linked-modules card of the quote detail.
class QuoteInvoiceSection extends StatelessWidget {
  const QuoteInvoiceSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('quote_invoice_section'),
      children: [
        const Icon(
          Icons.receipt_long_outlined,
          size: 22,
          color: AppColors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Faturamento',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Gerencie cobranças, parcelas e pagamentos deste orçamento',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('quote_invoice_open_button'),
          onPressed: () => context.push(AppRoutes.quotesInvoices(quoteId)),
          child: const Text('Gerenciar'),
        ),
      ],
    );
  }
}
