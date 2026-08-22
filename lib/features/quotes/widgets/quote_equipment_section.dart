import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Compact entry row for associating inventory equipment, rendered inside the
/// grouped linked-modules card of the quote detail.
class QuoteEquipmentSection extends StatelessWidget {
  const QuoteEquipmentSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('quote_equipment_section'),
      children: [
        const Icon(
          Icons.inventory_2_outlined,
          size: 22,
          color: AppColors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Equipamentos do evento',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Associe itens do inventário (sem reserva automática)',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('quote_equipment_open_button'),
          onPressed: () => context.push(AppRoutes.quotesEquipment(quoteId)),
          child: const Text('Gerenciar'),
        ),
      ],
    );
  }
}
