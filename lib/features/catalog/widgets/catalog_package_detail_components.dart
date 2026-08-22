import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/catalog_package_component.dart';
import '../utils/catalog_quantity_parser.dart';
import 'catalog_section_header.dart';

/// Composition block shown in the package detail, mirroring the approved
/// reference: COMPOSIÇÃO title, component name + quantity on the right and the
/// "N itens • M unidades" summary at the end.
class CatalogPackageDetailComponents extends StatelessWidget {
  const CatalogPackageDetailComponents({
    super.key,
    required this.components,
  });

  final List<CatalogPackageComponent> components;

  @override
  Widget build(BuildContext context) {
    if (components.isEmpty) {
      return const SizedBox.shrink();
    }

    final total = components.fold<double>(
      0,
      (sum, component) => sum + component.quantityPerPackage,
    );
    final countText =
        components.length == 1 ? '1 item' : '${components.length} itens';
    final totalText = CatalogQuantityParser.formatForInput(total);
    final unitText = total == 1 ? 'unidade' : 'unidades';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CatalogSectionHeader(title: 'Composição'),
        const SizedBox(height: 8),
        for (final component in components)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              key: Key(
                'catalog_detail_package_component_${component.catalogItemId}',
              ),
              children: [
                Expanded(
                  child: Text(
                    component.nameSnapshot,
                    style: AppTextStyles.bodyMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _quantityLabel(component),
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
        const SizedBox(height: 12),
        Text(
          '$countText • $totalText $unitText',
          key: const Key('catalog_detail_package_components_summary'),
          style: AppTextStyles.caption.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  static String _quantityLabel(CatalogPackageComponent component) {
    final quantity = CatalogQuantityParser.formatForInput(
      component.quantityPerPackage,
    );
    if (component.typeSnapshot == 'Serviço') {
      final unit = quantity == '1' ? 'serviço' : 'serviços';
      return '$quantity $unit';
    }
    return '$quantity un.';
  }
}
