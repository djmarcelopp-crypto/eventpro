import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_text_field.dart';
import '../catalog_category.dart';
import '../catalog_item_type.dart';
import '../models/catalog_item.dart';
import '../utils/catalog_package_component_search.dart';
import '../utils/catalog_price_formatter.dart';
import '../utils/catalog_quantity_input_formatter.dart';
import '../utils/catalog_quantity_parser.dart';
import 'catalog_item_image_view.dart';

/// A component selected in the package composer, with its requested quantity.
class CatalogPackageComponentSelection {
  const CatalogPackageComponentSelection({
    required this.item,
    required this.quantity,
  });

  final CatalogItem item;
  final double quantity;
}

/// Bottom sheet that lets the user pick multiple catalog items at once, each
/// with its own editable quantity, without closing the sheet between picks.
class CatalogPackageComponentSelectorSheet extends StatefulWidget {
  const CatalogPackageComponentSelectorSheet({
    super.key,
    required this.items,
    required this.excludedIds,
  });

  final List<CatalogItem> items;
  final Set<String> excludedIds;

  @override
  State<CatalogPackageComponentSelectorSheet> createState() =>
      _CatalogPackageComponentSelectorSheetState();
}

class _CatalogPackageComponentSelectorSheetState
    extends State<CatalogPackageComponentSelectorSheet> {
  final _searchController = TextEditingController();
  final Map<String, TextEditingController> _quantityControllers = {};
  final Set<String> _selectedIds = {};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  List<CatalogItem> get _filteredItems {
    return CatalogPackageComponentSearch.filterSelectable(
      items: widget.items,
      excludedIds: widget.excludedIds,
      query: _query,
    );
  }

  bool get _hasAnySelectable {
    return CatalogPackageComponentSearch.filterSelectable(
      items: widget.items,
      excludedIds: widget.excludedIds,
    ).isNotEmpty;
  }

  TextEditingController _quantityFor(CatalogItem item) {
    return _quantityControllers.putIfAbsent(
      item.id,
      () => TextEditingController(text: '1'),
    );
  }

  void _toggle(CatalogItem item) {
    setState(() {
      if (_selectedIds.contains(item.id)) {
        _selectedIds.remove(item.id);
      } else {
        _selectedIds.add(item.id);
        _quantityFor(item);
      }
    });
  }

  List<CatalogPackageComponentSelection>? _buildSelections() {
    final selections = <CatalogPackageComponentSelection>[];
    for (final id in _selectedIds) {
      final item = widget.items
          .where((current) => current.id == id)
          .firstOrNull;
      if (item == null) {
        continue;
      }
      final quantity = CatalogQuantityParser.tryParse(
        _quantityControllers[id]!.text,
      );
      if (quantity == null || quantity <= 0) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'A quantidade deve ser maior que zero para ${item.name}',
                style: const TextStyle(color: AppColors.white),
              ),
              backgroundColor: AppColors.error,
            ),
          );
        return null;
      }
      selections.add(
        CatalogPackageComponentSelection(item: item, quantity: quantity),
      );
    }
    return selections;
  }

  void _confirm() {
    final selections = _buildSelections();
    if (selections == null || selections.isEmpty) {
      return;
    }
    Navigator.of(context).pop(selections);
  }

  @override
  Widget build(BuildContext context) {
    final filteredItems = _filteredItems;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Adicionar itens ao pacote', style: AppTextStyles.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Selecione os itens desejados e defina a quantidade de cada um.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 16),
            AppTextField(
              key: const Key('catalog_package_component_search_field'),
              label: 'Buscar item',
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 16),
            if (!_hasAnySelectable) ...[
              Text(
                'Nenhum equipamento ou serviço ativo disponível para incluir.',
                style: AppTextStyles.bodyMedium,
              ),
            ] else if (filteredItems.isEmpty) ...[
              Text(
                'Nenhum item encontrado para a busca.',
                style: AppTextStyles.bodyMedium,
              ),
            ] else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: filteredItems.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    final selected = _selectedIds.contains(item.id);

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: Key('catalog_package_option_${item.id}'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _toggle(item),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    size: 20,
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.secondaryText,
                                  ),
                                  const SizedBox(width: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: CatalogItemImageView(
                                      imageReference: item.imageReference,
                                      width: 48,
                                      height: 48,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: AppTextStyles.titleSmall,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${item.category.label} • ${item.type.label}',
                                          style: AppTextStyles.caption,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${CatalogPriceFormatter.format(item.price)} / ${item.unit}',
                                          style: AppTextStyles.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (selected) ...[
                                const SizedBox(height: 10),
                                AppTextField(
                                  key: Key(
                                    'catalog_package_quantity_${item.id}',
                                  ),
                                  label: 'Quantidade',
                                  controller: _quantityFor(item),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [
                                    CatalogQuantityInputFormatter(),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('catalog_package_add_selected_button'),
                onPressed: _selectedIds.isEmpty ? null : _confirm,
                child: Text(
                  _selectedIds.isEmpty
                      ? 'Adicionar'
                      : 'Adicionar (${_selectedIds.length})',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<List<CatalogPackageComponentSelection>?>
showCatalogPackageComponentSelector({
  required BuildContext context,
  required List<CatalogItem> items,
  required Set<String> excludedIds,
}) {
  return showModalBottomSheet<List<CatalogPackageComponentSelection>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
        ),
        child: CatalogPackageComponentSelectorSheet(
          items: items,
          excludedIds: excludedIds,
        ),
      );
    },
  );
}
