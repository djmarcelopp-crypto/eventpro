import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/client_list_controller.dart';

/// Sort selector used by the clients list.
class ClientSortSelector extends StatelessWidget {
  const ClientSortSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ClientListSort selected;
  final ValueChanged<ClientListSort> onChanged;

  static const _labels = <ClientListSort, String>{
    ClientListSort.name: 'Nome',
  };

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<ClientListSort>(
        key: const Key('client_sort_selector'),
        value: selected,
        dropdownColor: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        style: AppTextStyles.bodyMedium,
        icon: const Icon(Icons.arrow_drop_down, color: AppColors.primary),
        items: [
          for (final sort in ClientListSort.values)
            DropdownMenuItem(
              value: sort,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.sort_by_alpha,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Ordenar por: ${_labels[sort]}',
                    style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) {
            onChanged(value);
          }
        },
      ),
    );
  }
}
