import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Compact entry row for logistics/vehicles, rendered inside the grouped
/// linked-modules card of the quote detail.
class QuoteVehicleSection extends StatelessWidget {
  const QuoteVehicleSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('quote_vehicle_section'),
      children: [
        const Icon(
          Icons.local_shipping_outlined,
          size: 22,
          color: AppColors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Logística / Transporte',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Veículos, motorista opcional e custo de frete',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('quote_vehicle_open_button'),
          onPressed: () => context.push(AppRoutes.quotesVehicles(quoteId)),
          child: const Text('Gerenciar'),
        ),
      ],
    );
  }
}
