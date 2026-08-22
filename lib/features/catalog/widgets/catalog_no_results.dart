import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Empty state shown when the catalog list has no items matching the current
/// search/filter.
class CatalogNoResults extends StatelessWidget {
  const CatalogNoResults({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off,
            size: 32,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 8),
          Text(
            'Nenhum item encontrado',
            style: AppTextStyles.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Ajuste a busca ou os filtros para ver mais resultados.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
