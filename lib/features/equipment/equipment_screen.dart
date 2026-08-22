import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import 'equipment_feedback.dart';
import 'models/equipment_list_summary.dart';
import 'providers/equipment_category_provider.dart';
import 'providers/equipment_filters_provider.dart';
import 'providers/equipment_list_controller.dart';
import 'providers/equipment_list_summary_provider.dart';
import 'providers/equipment_provider.dart';
import 'widgets/equipment_empty_state.dart';
import 'widgets/equipment_filters_bar.dart';
import 'widgets/equipment_list_item.dart';
import 'widgets/equipment_page_header.dart';
import 'widgets/equipment_pagination_bar.dart';
import 'widgets/equipment_summary_cards.dart';

class EquipmentScreen extends ConsumerWidget {
  const EquipmentScreen({super.key});

  Future<void> _openNew(BuildContext context) async {
    final created = await context.push<bool>(AppRoutes.equipmentNew);
    if (created == true && context.mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        EquipmentFeedbackPresenter.showSnackBar(
          EquipmentFeedback.equipmentCreated,
        );
      });
    }
  }

  String _categoryName(WidgetRef ref, String categoryId) {
    for (final category
        in ref.read(equipmentCategoryProvider).value ?? const []) {
      if (category.id == categoryId) {
        return category.name;
      }
    }
    return 'Categoria';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(equipmentProvider);
    final summaryAsync = ref.watch(equipmentListSummaryProvider);
    final filters = ref.watch(equipmentFiltersProvider);
    final listState = ref.watch(equipmentListControllerProvider);
    final categories = ref.watch(equipmentCategoryProvider).value ?? const [];

    return Scaffold(
      appBar: EquipmentPageHeader(
        count: summaryAsync.value?.totalItems ?? 0,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.dashboard);
          }
        },
        actions: [
          AppHeaderAction(
            key: const Key('equipment_categories_button'),
            glyph: AppIconGlyph.tag,
            tooltip: 'Categorias',
            onPressed: () => context.push(AppRoutes.equipmentCategories),
          ),
          AppHeaderAction(
            key: const Key('equipment_new_button'),
            glyph: AppIconGlyph.add,
            tooltip: 'Novo equipamento',
            onPressed: () => _openNew(context),
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          final view = computeEquipmentListView(
            items: items,
            filters: filters,
            state: listState,
          );
          final hasItems = items.isNotEmpty;
          final showEmpty = !hasItems || view.pageItems.isEmpty;

          return CustomScrollView(
            key: const Key('equipment_scroll'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EquipmentSummaryCards(
                        summary:
                            summaryAsync.value ?? EquipmentListSummary.empty,
                      ),
                      const SizedBox(height: 28),
                      EquipmentFiltersBar(
                        filters: filters,
                        categories: categories,
                        sort: listState.sort,
                        onCategoryChanged: (categoryId) => ref
                            .read(equipmentFiltersProvider.notifier)
                            .setCategoryId(categoryId),
                        onStatusChanged: (status) => ref
                            .read(equipmentFiltersProvider.notifier)
                            .setStatus(status),
                        onNameQueryChanged: (query) => ref
                            .read(equipmentFiltersProvider.notifier)
                            .setNameQuery(query),
                        onSortChanged: (sort) => ref
                            .read(equipmentListControllerProvider.notifier)
                            .setSort(sort),
                        onClear: () =>
                            ref.read(equipmentFiltersProvider.notifier).clear(),
                      ),
                    ],
                  ),
                ),
              ),
              if (showEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                    child: EquipmentEmptyState(
                      onNewEquipment: () => _openNew(context),
                      hasActiveFilters: filters.hasActiveFilters,
                      onClearFilters: () =>
                          ref.read(equipmentFiltersProvider.notifier).clear(),
                    ),
                  ),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                  sliver: SliverList.separated(
                    key: const Key('equipment_list'),
                    itemCount: view.pageItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final equipment = view.pageItems[index];
                      return EquipmentListItem(
                        equipment: equipment,
                        categoryName: _categoryName(ref, equipment.categoryId),
                        onTap: () => context.push(
                          AppRoutes.equipmentDetail(equipment.id),
                        ),
                      );
                    },
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  sliver: SliverToBoxAdapter(
                    child: EquipmentPaginationBar(
                      page: listState.page,
                      pageSize: EquipmentListUiState.pageSize,
                      totalItems: view.totalFiltered,
                      totalPages: view.totalPages,
                      onPrevious: () => ref
                          .read(equipmentListControllerProvider.notifier)
                          .previousPage(),
                      onNext: () => ref
                          .read(equipmentListControllerProvider.notifier)
                          .nextPage(),
                      onPageChanged: (page) => ref
                          .read(equipmentListControllerProvider.notifier)
                          .goToPage(page),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: '$error',
          onRetry: () => ref.read(equipmentProvider.notifier).reload(),
        ),
      ),
    );
  }
}
