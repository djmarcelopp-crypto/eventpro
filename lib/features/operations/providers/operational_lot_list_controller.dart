import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot.dart';
import '../models/operational_lot_filters.dart';
import '../models/operational_lot_status.dart';
import 'filtered_operational_lots_provider.dart';
import 'operational_lot_filters_provider.dart';

/// UI state driving the operational lot list pagination.
///
/// The status filter lives in [operationalLotFiltersProvider]; this state
/// only carries the page index (same split as the equipment list pattern).
class OperationalLotListUiState {
  const OperationalLotListUiState({this.page = 0});

  /// Page size for the operational lot list.
  static const int pageSize = 20;

  final int page;

  OperationalLotListUiState copyWith({int? page}) {
    return OperationalLotListUiState(page: page ?? this.page);
  }
}

class OperationalLotListController
    extends Notifier<OperationalLotListUiState> {
  @override
  OperationalLotListUiState build() {
    // Any filter change resets the list back to page 1.
    ref.listen(operationalLotFiltersProvider, (_, _) {
      state = state.copyWith(page: 0);
    });
    return const OperationalLotListUiState();
  }

  void nextPage() {
    final totalPages = _totalPages();
    if (state.page + 1 < totalPages) {
      state = state.copyWith(page: state.page + 1);
    }
  }

  void previousPage() {
    if (state.page > 0) {
      state = state.copyWith(page: state.page - 1);
    }
  }

  void goToPage(int page) {
    final totalPages = _totalPages();
    if (page >= 0 && page < totalPages) {
      state = state.copyWith(page: page);
    }
  }

  int _totalPages() {
    final items = ref.read(filteredOperationalLotsProvider).value;
    if (items == null || items.isEmpty) {
      return 0;
    }
    return (items.length / OperationalLotListUiState.pageSize).ceil();
  }
}

final operationalLotListControllerProvider =
    NotifierProvider<OperationalLotListController, OperationalLotListUiState>(
      OperationalLotListController.new,
    );

/// Immutable derived data used by the operational lot list.
class OperationalLotListView {
  const OperationalLotListView({
    required this.pageItems,
    required this.totalFiltered,
    required this.totalPages,
    required this.startIndex,
    required this.endIndex,
  });

  /// Lots of the current page.
  final List<OperationalLot> pageItems;

  /// Total of lots in the filtered pool, before pagination.
  final int totalFiltered;

  /// Total page count for the active filters.
  final int totalPages;

  /// 1-based index of the first lot on the current page (for the counter).
  final int startIndex;

  /// 1-based index of the last lot on the current page (for the counter).
  final int endIndex;
}

/// Computes the page items shown by the operational lot list.
///
/// The persistence layer already exposes `LIMIT/OFFSET` pagination for future
/// service-level usage; the UI state follows the established EventPRO pattern
/// of filtering/paginating over the loaded pool (see equipment/contracts).
OperationalLotListView computeOperationalLotListView({
  required List<OperationalLot> items,
  required OperationalLotFilters filters,
  required OperationalLotListUiState state,
}) {
  final filtered = _applyStatus(items, filters.status);
  final sorted = _sortNewestFirst(filtered);

  final totalFiltered = sorted.length;
  final totalPages = totalFiltered == 0
      ? 0
      : (totalFiltered / OperationalLotListUiState.pageSize).ceil();

  final start = state.page * OperationalLotListUiState.pageSize;
  final end = (start + OperationalLotListUiState.pageSize)
      .clamp(0, totalFiltered)
      .toInt();
  final pageItems =
      start >= totalFiltered ? const <OperationalLot>[] : sorted.sublist(start, end);

  return OperationalLotListView(
    pageItems: pageItems,
    totalFiltered: totalFiltered,
    totalPages: totalPages,
    startIndex: totalFiltered == 0 ? 0 : start + 1,
    endIndex: end,
  );
}

List<OperationalLot> _applyStatus(
  List<OperationalLot> items,
  OperationalLotStatus? status,
) {
  if (status == null) {
    return items;
  }
  return [
    for (final lot in items)
      if (lot.status == status) lot,
  ];
}

List<OperationalLot> _sortNewestFirst(List<OperationalLot> items) {
  final sorted = [...items]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return sorted;
}
