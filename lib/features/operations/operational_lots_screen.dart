import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import 'models/operational_lot_summary.dart';
import 'providers/operational_lot_filters_provider.dart';
import 'providers/operational_lot_list_controller.dart';
import 'providers/operational_lot_list_view_provider.dart';
import 'providers/operational_lot_summary_provider.dart';
import 'providers/operational_lots_provider.dart';
import 'providers/operations_search_provider.dart';
import 'widgets/operational_lot_empty_state.dart';
import 'widgets/operational_lot_filters_bar.dart';
import 'widgets/operational_lot_list_item.dart';
import 'widgets/operational_lot_page_header.dart';
import 'widgets/operational_lot_pagination_bar.dart';
import 'widgets/operational_lot_summary_cards.dart';

/// Premium screen of OPERAÇÕES → LOTES OPERACIONAIS, following the approved
/// OPPER PRO pattern (Estoque/Equipe): summary cards, premium filters,
/// compact enterprise list, pagination and loading/error/empty states.
class OperationalLotsScreen extends ConsumerWidget {
  const OperationalLotsScreen({super.key});

  void _openNew(BuildContext context) {
    context.push(AppRoutes.operationsLotNew);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lotsAsync = ref.watch(operationalLotsProvider);
    final summaryAsync = ref.watch(operationalLotSummaryProvider);
    final filters = ref.watch(operationalLotFiltersProvider);
    final query = ref.watch(operationsSearchProvider);
    final listState = ref.watch(operationalLotListControllerProvider);
    final viewAsync = ref.watch(operationalLotListViewProvider);

    return Scaffold(
      appBar: OperationalLotPageHeader(
        count: summaryAsync.value?.total ?? 0,
        eyebrow: 'OPERAÇÕES',
        title: 'OPERAÇÕES DOS EVENTOS',
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.dashboard);
          }
        },
        actions: [
          AppHeaderAction(
            key: const Key('operational_lots_new_button'),
            glyph: AppIconGlyph.add,
            tooltip: 'Novo lote operacional',
            onPressed: () => _openNew(context),
          ),
        ],
      ),
      body: lotsAsync.when(
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: '$error',
          onRetry: () => ref.read(operationalLotsProvider.notifier).reload(),
        ),
        data: (_) {
          final view = viewAsync.value;
          final hasLots = (lotsAsync.value?.isNotEmpty ?? false);
          final showEmpty =
              (view == null) || hasLots == false || view.pageItems.isEmpty;

          return CustomScrollView(
            key: const Key('operational_lots_scroll'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OperationalLotSummaryCards(
                        summary:
                            summaryAsync.value ??
                            OperationalLotSummary.fromLots(const []),
                      ),
                      const SizedBox(height: 28),
                      OperationalLotFiltersBar(
                        filters: filters,
                        query: query,
                        onStatusChanged: (status) => ref
                            .read(operationalLotFiltersProvider.notifier)
                            .setStatus(status),
                        onQueryChanged: (value) => ref
                            .read(operationsSearchProvider.notifier)
                            .setQuery(value),
                        onClear: () {
                          ref
                              .read(operationalLotFiltersProvider.notifier)
                              .clear();
                          ref.read(operationsSearchProvider.notifier).clear();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (showEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                    child: OperationalLotEmptyState(
                      onNewLot: () => _openNew(context),
                      hasActiveFilters:
                          filters.isFiltering || query.trim().isNotEmpty,
                      onClearFilters: () {
                        ref
                            .read(operationalLotFiltersProvider.notifier)
                            .clear();
                        ref.read(operationsSearchProvider.notifier).clear();
                      },
                    ),
                  ),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                  sliver: SliverList.separated(
                    key: const Key('operational_lots_list'),
                    itemCount: view.pageItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final lot = view.pageItems[index];
                      return OperationalLotListItem(
                        lot: lot,
                        onTap: () =>
                            context.push(AppRoutes.operationsLotDetail(lot.id)),
                      );
                    },
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  sliver: SliverToBoxAdapter(
                    child: OperationalLotPaginationBar(
                      page: listState.page,
                      pageSize: OperationalLotListUiState.pageSize,
                      totalItems: view.totalFiltered,
                      totalPages: view.totalPages,
                      onPrevious: () => ref
                          .read(operationalLotListControllerProvider.notifier)
                          .previousPage(),
                      onNext: () => ref
                          .read(operationalLotListControllerProvider.notifier)
                          .nextPage(),
                      onPageChanged: (page) => ref
                          .read(operationalLotListControllerProvider.notifier)
                          .goToPage(page),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
