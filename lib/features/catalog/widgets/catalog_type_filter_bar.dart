import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../catalog_item_type.dart';

/// Type filter used by the catalog list: Todos / Equipamentos / Serviços /
/// PACOTES, mirroring the approved reference.
class CatalogTypeFilterBar extends StatelessWidget {
  const CatalogTypeFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final CatalogItemType? selected;
  final ValueChanged<CatalogItemType?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _TypeChip(
          key: const Key('catalog_filter_all'),
          label: 'Todos',
          selected: selected == null,
          onTap: () => onChanged(null),
        ),
        _TypeChip(
          key: const Key('catalog_filter_equipment'),
          label: 'Equipamentos',
          selected: selected == CatalogItemType.equipment,
          onTap: () => onChanged(CatalogItemType.equipment),
        ),
        _TypeChip(
          key: const Key('catalog_filter_service'),
          label: 'Serviços',
          selected: selected == CatalogItemType.service,
          onTap: () => onChanged(CatalogItemType.service),
        ),
        _TypeChip(
          key: const Key('catalog_filter_package'),
          label: 'PACOTES',
          selected: selected == CatalogItemType.package,
          onTap: () => onChanged(CatalogItemType.package),
        ),
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppColors.primary.withValues(alpha: 0.22),
      backgroundColor: AppColors.surfaceVariant,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      labelStyle: AppTextStyles.bodyMedium.copyWith(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? AppColors.primary : AppColors.secondaryText,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    );
  }
}
