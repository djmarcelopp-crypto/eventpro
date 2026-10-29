import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/module_reader/module_reader.dart';
import '../catalog_category.dart';
import '../catalog_item_type.dart';
import '../models/catalog_item.dart';
import '../utils/catalog_price_formatter.dart';

/// PAISAGEM — ficha ampliada do item de catálogo.
///
/// Mostra composição (quando é pacote), descrição, unidade e preço REAIS. Nada
/// é estimado: os componentes vêm de `item.components`.
class CatalogItemReaderPanel extends StatelessWidget {
  const CatalogItemReaderPanel({
    super.key,
    required this.item,
    required this.onOpenDetail,
  });

  final CatalogItem item;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final description = item.description?.trim();
    final components = item.components;

    return ModuleReaderPanel(
      eyebrow: item.type.label,
      title: item.name,
      subtitle: item.category.label,
      badge: ModuleReaderBadge(
        label: item.active ? 'Ativo' : 'Inativo',
        color: item.active ? AppColors.success : AppColors.secondaryText,
      ),
      sections: [
        ModuleReaderSection(
          title: 'Comercial',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ModuleReaderStatGrid(
                stats: [
                  ModuleReaderStat(
                    label: 'Preço',
                    value: CatalogPriceFormatter.format(item.price),
                    emphasis: true,
                  ),
                  ModuleReaderStat(label: 'Unidade', value: item.unit),
                  ModuleReaderStat(label: 'Tipo', value: item.type.label),
                ],
              ),
            ],
          ),
        ),
        if (description != null && description.isNotEmpty)
          ModuleReaderSection(
            title: 'Descrição',
            child: Text(
              description,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.mutedWhite,
                height: 1.5,
              ),
            ),
          ),
        if (components.isNotEmpty)
          ModuleReaderSection(
            title: 'Composição do pacote',
            trailing: Text(
              '${components.length} ${components.length == 1 ? 'item' : 'itens'}',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            child: Column(
              children: [
                for (final component in components)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            component.nameSnapshot,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${_quantity(component.quantityPerPackage)} ${component.unitSnapshot}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ModuleReaderSection(
          title: 'Ficha',
          child: Column(
            children: [
              ModuleReaderRow(
                label: 'Categoria',
                value: item.category.label,
              ),
              ModuleReaderRow(label: 'Unidade', value: item.unit),
              ModuleReaderRow(
                label: 'Situação',
                value: item.active ? 'Disponível no catálogo' : 'Desativado',
              ),
              if (item.imageReference != null &&
                  item.imageReference!.trim().isNotEmpty)
                ModuleReaderRow(
                  label: 'Imagem',
                  value: item.imageReference!.trim(),
                ),
            ],
          ),
        ),
      ],
      actions: [
        ModuleReaderAction(
          label: 'Abrir ficha completa',
          icon: Icons.open_in_new_rounded,
          primary: true,
          onPressed: onOpenDetail,
        ),
      ],
    );
  }

  static String _quantity(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2).replaceAll('.', ',');
  }
}
