import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../catalog/catalog_category.dart';
import '../../catalog/catalog_item_type.dart';
import '../../catalog/models/catalog_item.dart';
import '../../catalog/providers/catalog_provider.dart';
import '../../catalog/utils/catalog_price_formatter.dart';
import '../../catalog/widgets/catalog_item_image_view.dart';
import '../utils/quote_catalog_search.dart';

class QuoteCatalogItemSelectorSheet extends ConsumerStatefulWidget {
  const QuoteCatalogItemSelectorSheet({
    super.key,
    required this.items,
    required this.existingCatalogItemIds,
    required this.pageContext,
  });

  final List<CatalogItem> items;
  final Set<String> existingCatalogItemIds;
  final BuildContext pageContext;

  @override
  ConsumerState<QuoteCatalogItemSelectorSheet> createState() =>
      _QuoteCatalogItemSelectorSheetState();
}

class _QuoteCatalogItemSelectorSheetState
    extends ConsumerState<QuoteCatalogItemSelectorSheet> {
  final _searchController = TextEditingController();
  final Set<String> _selectedItemIds = {};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Mescla a lista de base recebida no construtor com o catálogo vigente,
  /// de modo que um item recém-cadastrado (com id ausente em [widget.items])
  /// apareça imediatamente na lista, sem substituir a base e sem duplicar.
  List<CatalogItem> get _catalogItems {
    final base = widget.items;
    final byId = {for (final item in base) item.id};
    return [
      ...base,
      for (final item in ref.watch(catalogProvider))
        if (!byId.contains(item.id)) item,
    ];
  }

  List<CatalogItem> get _activeItems {
    return QuoteCatalogSearch.filterActive(_catalogItems, _query);
  }

  List<CatalogItem> get _selectedItems {
    return _catalogItems
        .where((item) => _selectedItemIds.contains(item.id))
        .toList(growable: false);
  }

  void _toggleItem(CatalogItem item) {
    if (widget.existingCatalogItemIds.contains(item.id)) {
      return;
    }

    setState(() {
      if (!_selectedItemIds.add(item.id)) {
        _selectedItemIds.remove(item.id);
      }
    });
  }

  void _confirmSelection() {
    final selectedItems = _selectedItems;
    if (selectedItems.isEmpty) {
      return;
    }
    Navigator.of(context).pop(selectedItems);
  }

  /// Abre o cadastro de novo item por cima da modal, preservando a seleção
  /// atual e a busca. Ao voltar com sucesso (`true`), localiza o item
  /// recém-criado no catálogo e o seleciona automaticamente.
  Future<void> _openNewCatalogItem() async {
    // Snapshot dos ids já conhecidos ANTES do cadastro, para reconhecer o
    // item recém-criado após o retorno.
    final knownBefore = <String>{for (final item in widget.items) item.id};

    final created = await widget.pageContext.push<bool>(AppRoutes.catalogNew);

    if (!mounted || created != true) {
      return;
    }

    // Relê o catálogo (o provider já foi atualizado pelo novo cadastro) e
    // procura o item que ainda não existia antes — o recém-criado.
    final itemsAfter = ref.read(catalogProvider);
    final newlyCreated = itemsAfter
        .where((item) => !knownBefore.contains(item.id))
        .toList();

    setState(() {
      for (final item in newlyCreated) {
        _selectedItemIds.add(item.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeItems = _activeItems;
    final hasAnyActive = _catalogItems.any((item) => item.active);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return SafeArea(
      child: SizedBox(
        height: maxHeight,
        child: Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Adicionar itens do catálogo',
                style: AppTextStyles.titleMedium,
              ),
              const SizedBox(height: 16),
              AppTextField(
                key: const Key('quote_catalog_search_field'),
                label: 'Buscar item',
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 12),
              // Ação permanente: cadastrar um novo item sem sair da montagem.
              OutlinedButton.icon(
                key: const Key('quote_new_catalog_item_button'),
                onPressed: _openNewCatalogItem,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novo item'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 16),
              if (!hasAnyActive) ...[
                Text(
                  'Nenhum item ativo no catálogo. Cadastre um item para '
                  'continuar o orçamento.',
                  style: AppTextStyles.bodyMedium,
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  key: const Key('quote_register_catalog_item_button'),
                  label: 'Cadastrar item',
                  onPressed: _openNewCatalogItem,
                ),
              ] else if (activeItems.isEmpty) ...[
                Text(
                  'Nenhum item encontrado para a busca.',
                  style: AppTextStyles.bodyMedium,
                ),
              ] else ...[
                Expanded(
                  child: ListView.separated(
                    itemCount: activeItems.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = activeItems[index];
                      final isDuplicate = widget.existingCatalogItemIds
                          .contains(item.id);
                      final isSelected = _selectedItemIds.contains(item.id);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: Key('quote_catalog_option_${item.id}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: isDuplicate ? null : () => _toggleItem(item),
                          child: Opacity(
                            opacity: isDuplicate ? 0.5 : 1,
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.border,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: CatalogItemImageView(
                                      imageReference: item.imageReference,
                                      width: 56,
                                      height: 56,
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
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            if (item.isPackage) ...[
                                              Container(
                                                key: Key(
                                                  'quote_catalog_package_badge_${item.id}',
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      AppColors.surfaceVariant,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: AppColors.border,
                                                  ),
                                                ),
                                                child: Text(
                                                  'Pacote',
                                                  style: AppTextStyles.caption
                                                      .copyWith(
                                                        color:
                                                            AppColors.primary,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Expanded(
                                              child: Text(
                                                '${item.category.label} • ${item.type.label}',
                                                style: AppTextStyles.caption,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (item.isPackage) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            item.components.length == 1
                                                ? '1 item incluído'
                                                : '${item.components.length} itens incluídos',
                                            key: Key(
                                              'quote_catalog_package_summary_${item.id}',
                                            ),
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                  color:
                                                      AppColors.secondaryText,
                                                ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Text(
                                          '${CatalogPriceFormatter.format(item.price)} / ${item.unit}',
                                          style: AppTextStyles.bodyMedium,
                                        ),
                                        if (isDuplicate) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            'Já adicionado ao orçamento',
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                  color: AppColors.warning,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Checkbox(
                                    key: Key(
                                      'quote_catalog_checkbox_${item.id}',
                                    ),
                                    value: isDuplicate || isSelected,
                                    onChanged: isDuplicate
                                        ? null
                                        : (_) => _toggleItem(item),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  key: const Key('quote_catalog_add_selected_button'),
                  label: _selectedItemIds.isEmpty
                      ? 'Selecione os itens'
                      : 'Adicionar selecionados (${_selectedItemIds.length})',
                  onPressed: _selectedItemIds.isEmpty
                      ? null
                      : _confirmSelection,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<List<CatalogItem>?> showQuoteCatalogItemSelector({
  required BuildContext context,
  required List<CatalogItem> items,
  required Set<String> existingCatalogItemIds,
}) {
  return showModalBottomSheet<List<CatalogItem>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return QuoteCatalogItemSelectorSheet(
        items: items,
        existingCatalogItemIds: existingCatalogItemIds,
        pageContext: context,
      );
    },
  );
}
