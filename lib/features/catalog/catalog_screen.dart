import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/widgets/module_reader/module_reader.dart';
import 'catalog_list_feedback.dart';
import 'catalog_item_type.dart';
import 'models/catalog_item.dart';
import 'providers/catalog_list_controller.dart';
import 'providers/catalog_provider.dart';
import 'utils/catalog_list_labels.dart';
import 'widgets/catalog_empty_state.dart';
import 'widgets/catalog_list_item_row.dart';
import 'widgets/catalog_item_reader_panel.dart';
import 'widgets/catalog_no_results.dart';
import 'widgets/catalog_page_header.dart';
import 'widgets/catalog_pagination_bar.dart';
import 'widgets/catalog_search_field.dart';
import 'widgets/catalog_section_header.dart';
import 'widgets/catalog_sort_selector.dart';
import 'widgets/catalog_type_filter_bar.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _searchController = TextEditingController();

  /// PADRÃO DE NAVEGAÇÃO DOS MÓDULOS — item em leitura ampliada (paisagem).
  String? _readerItemId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openItemDetail(String itemId) {
    if (ModuleReaderLayout.isWide(context)) {
      setState(() => _readerItemId = itemId);
      return;
    }
    context.push(AppRoutes.catalogDetail(itemId));
  }

  Future<void> _openNewItem() async {
    final type = ref.read(catalogListControllerProvider).typeFilter;
    final created = await context.push<bool>(AppRoutes.catalogNew, extra: type);

    if (created == true && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          CatalogListFeedbackPresenter.showSnackBar(
            CatalogListFeedback.created,
          );
        }
      });
    }
  }

  void _setQuery(String value) {
    ref.read(catalogListControllerProvider.notifier).setQuery(value);
  }

  void _setTypeFilter(CatalogItemType? value) {
    ref.read(catalogListControllerProvider.notifier).setTypeFilter(value);
  }

  void _setSort(CatalogListSort value) {
    ref.read(catalogListControllerProvider.notifier).setSort(value);
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(catalogProvider);
    final state = ref.watch(catalogListControllerProvider);
    final view = computeCatalogListView(items: items, state: state);

    CatalogItem? selectedItem;
    for (final item in items) {
      if (item.id == _readerItemId) {
        selectedItem = item;
        break;
      }
    }

    return Scaffold(
      // Preto cheio, o mesmo fundo da Home mobile e de Clientes.
      backgroundColor: Colors.black,
      appBar: CatalogPageHeader(
        title: 'Catálogo',
        typeFilter: state.typeFilter,
        onNewItem: _openNewItem,
        showNewItemButton: items.isNotEmpty,
      ),
      body: items.isEmpty
          ? CatalogEmptyState(onNewItem: _openNewItem)
          : ModuleReaderLayout(
              list: ListView(
              key: const Key('catalog_scroll'),
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
              children: [
                CatalogSearchField(
                  controller: _searchController,
                  onChanged: _setQuery,
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: CatalogTypeFilterBar(
                        selected: state.typeFilter,
                        onChanged: _setTypeFilter,
                      ),
                    ),
                    const SizedBox(width: 12),
                    CatalogSortSelector(
                      selected: state.sort,
                      onChanged: _setSort,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                CatalogSectionHeader(
                  title: CatalogListLabels.sectionTitle(state.typeFilter),
                ),
                const SizedBox(height: 12),
                if (view.pageItems.isEmpty)
                  const CatalogNoResults()
                else
                  // Cartões: 12 de respiro entre eles no lugar do filete, que
                  // fazia cada item parecer uma linha de tabela apertada.
                  for (var i = 0; i < view.pageItems.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    CatalogListItemRow(
                      key: Key('catalog_list_item_${view.pageItems[i].id}'),
                      item: view.pageItems[i],
                      onTap: () => _openItemDetail(view.pageItems[i].id),
                    ),
                  ],
                const SizedBox(height: 12),
                CatalogPaginationBar(
                  page: state.page,
                  pageSize: CatalogListUiState.pageSize,
                  totalItems: view.totalFiltered,
                  totalPages: view.totalPages,
                  typeFilter: state.typeFilter,
                  onPageChanged: (page) => ref
                      .read(catalogListControllerProvider.notifier)
                      .goToPage(page),
                ),
              ],
            ),
              detail: selectedItem == null
                  ? null
                  : CatalogItemReaderPanel(
                      item: selectedItem,
                      onOpenDetail: () => context.push(
                        AppRoutes.catalogDetail(selectedItem!.id),
                      ),
                    ),
              placeholder: const ModuleReaderPlaceholder(
                message: 'Ficha ampliada do item',
              ),
            ),
    );
  }
}
