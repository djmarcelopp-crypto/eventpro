import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/catalog_list_controller.dart';

/// Sort selector used by the catalog list, mirroring the approved reference
/// ("Ordenar: Nome v").
class CatalogSortSelector extends StatelessWidget {
  const CatalogSortSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final CatalogListSort selected;
  final ValueChanged<CatalogListSort> onChanged;

  static const _labels = <CatalogListSort, String>{
    CatalogListSort.name: 'Nome',
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Ordenar:',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.secondaryText,
          ),
        ),
        const SizedBox(width: 6),
        DropdownButtonHideUnderline(
          child: DropdownButton<CatalogListSort>(
            key: const Key('catalog_sort_selector'),
            value: selected,
            dropdownColor: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            style: AppTextStyles.bodyMedium,
            icon: const Icon(
              Icons.arrow_drop_down,
              color: AppColors.primary,
            ),
            items: [
              for (final sort in CatalogListSort.values)
                DropdownMenuItem(
                  value: sort,
                  child: Text(
                    _labels[sort]!,
                    style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                onChanged(value);
              }
            },
          ),
        ),
      ],
    );
  }
}
