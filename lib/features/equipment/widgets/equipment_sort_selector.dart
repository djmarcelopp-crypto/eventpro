import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/equipment_list_controller.dart';

/// Sort selector used by the equipment list, mirroring the catalog pattern
/// ("Ordenar: Nome").
class EquipmentSortSelector extends StatelessWidget {
  const EquipmentSortSelector({
    super.key,
    required this.sort,
    required this.onSortChanged,
  });

  final EquipmentListSort sort;
  final ValueChanged<EquipmentListSort> onSortChanged;

  static const _labels = <EquipmentListSort, String>{
    EquipmentListSort.name: 'Nome',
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
          child: DropdownButton<EquipmentListSort>(
            key: const Key('equipment_sort_selector'),
            value: sort,
            dropdownColor: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            style: AppTextStyles.bodyMedium,
            icon: const Icon(
              Icons.arrow_drop_down,
              color: AppColors.primary,
            ),
            items: [
              for (final value in EquipmentListSort.values)
                DropdownMenuItem(
                  value: value,
                  child: Text(
                    _labels[value]!,
                    style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                onSortChanged(value);
              }
            },
          ),
        ),
      ],
    );
  }
}
