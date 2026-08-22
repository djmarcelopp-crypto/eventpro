import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/equipment.dart';
import '../models/equipment_filters.dart';
import '../utils/equipment_list_filter.dart';
import 'equipment_filters_provider.dart';
import 'equipment_provider.dart';

/// Sorting options available on the equipment list screen.
enum EquipmentListSort { name }

/// UI state driving the equipment list pagination and ordering.
///
/// Search/category/status filters live in [equipmentFiltersProvider]; this
/// state only carries the page index and the selected sort.
class EquipmentListUiState {
  const EquipmentListUiState({
    this.sort = EquipmentListSort.name,
    this.page = 0,
  });

  /// Page size for the compact enterprise list (approved reference).
  static const int pageSize = 50;

  final EquipmentListSort sort;
  final int page;

  EquipmentListUiState copyWith({
    EquipmentListSort? sort,
    int? page,
  }) {
    return EquipmentListUiState(
      sort: sort ?? this.sort,
      page: page ?? this.page,
    );
  }
}

class EquipmentListController extends Notifier<EquipmentListUiState> {
  @override
  EquipmentListUiState build() {
    // Any filter change resets the list back to page 1.
    ref.listen(equipmentFiltersProvider, (_, _) {
      state = state.copyWith(page: 0);
    });
    return const EquipmentListUiState();
  }

  void setSort(EquipmentListSort value) {
    state = state.copyWith(sort: value, page: 0);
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
    final filtered = EquipmentListFilter.apply(
      ref.read(equipmentProvider).value ?? const <Equipment>[],
      ref.read(equipmentFiltersProvider),
    );
    if (filtered.isEmpty) {
      return 0;
    }
    return (filtered.length / EquipmentListUiState.pageSize).ceil();
  }
}

final equipmentListControllerProvider =
    NotifierProvider<EquipmentListController, EquipmentListUiState>(
  EquipmentListController.new,
);

/// Sorts equipment according to the selected option.
List<Equipment> sortEquipments(
  List<Equipment> items,
  EquipmentListSort sort,
) {
  final sorted = [...items];
  switch (sort) {
    case EquipmentListSort.name:
      sorted.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
  }
  return sorted;
}

/// Immutable derived data used by the equipment list screen.
class EquipmentListView {
  const EquipmentListView({
    required this.pageItems,
    required this.totalFiltered,
    required this.totalPages,
    required this.startIndex,
    required this.endIndex,
  });

  /// Equipment of the current page.
  final List<Equipment> pageItems;

  /// Total of equipment in the filtered pool, before pagination.
  final int totalFiltered;

  /// Total page count for the active filters.
  final int totalPages;

  /// 1-based index of the first item on the current page (for the counter).
  final int startIndex;

  /// 1-based index of the last item on the current page (for the counter).
  final int endIndex;
}

/// Computes the page items shown by the equipment list.
EquipmentListView computeEquipmentListView({
  required List<Equipment> items,
  required EquipmentFilters filters,
  required EquipmentListUiState state,
}) {
  final filtered = EquipmentListFilter.apply(items, filters);
  final sorted = sortEquipments(filtered, state.sort);

  final totalFiltered = sorted.length;
  final totalPages = totalFiltered == 0
      ? 0
      : (totalFiltered / EquipmentListUiState.pageSize).ceil();

  final start = state.page * EquipmentListUiState.pageSize;
  final end = (start + EquipmentListUiState.pageSize)
      .clamp(0, totalFiltered)
      .toInt();
  final pageItems =
      start >= totalFiltered ? const <Equipment>[] : sorted.sublist(start, end);

  return EquipmentListView(
    pageItems: pageItems,
    totalFiltered: totalFiltered,
    totalPages: totalPages,
    startIndex: totalFiltered == 0 ? 0 : start + 1,
    endIndex: end,
  );
}
