import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';

/// Compact entry row for contracts, rendered inside the grouped
/// linked-modules card of the quote detail.
class QuoteContractSection extends StatelessWidget {
  const QuoteContractSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('quote_contract_section'),
      children: [
        const AppIcon(
          AppIconGlyph.documents,
          size: 22,
          color: AppColors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Contrato',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Gere, consulte status e cancele contratos',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('quote_contract_open_button'),
          onPressed: () => context.push(AppRoutes.quotesContracts(quoteId)),
          child: const Text('Gerenciar'),
        ),
      ],
    );
  }
}
