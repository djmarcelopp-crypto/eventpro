import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog_category.dart';
import '../catalog_item_type.dart';
import '../models/catalog_item.dart';
import 'catalog_provider.dart';

/// Sorting options available on the catalog list screen.
enum CatalogListSort { name }

/// UI state driving the catalog list screen.
class CatalogListUiState {
  const CatalogListUiState({
    this.query = '',
    this.typeFilter,
    this.sort = CatalogListSort.name,
    this.page = 0,
  });

  final String query;
  final CatalogItemType? typeFilter;
  final CatalogListSort sort;
  final int page;

  /// Page size mirrored from the reference ("Mostrando 12 de 42 pacotes").
  static const int pageSize = 12;

  bool get hasActiveFilters => query.trim().isNotEmpty || typeFilter != null;

  CatalogListUiState copyWith({
    String? query,
    CatalogItemType? typeFilter,
    bool clearTypeFilter = false,
    CatalogListSort? sort,
    int? page,
  }) {
    return CatalogListUiState(
      query: query ?? this.query,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      sort: sort ?? this.sort,
      page: page ?? this.page,
    );
  }
}

class CatalogListController extends Notifier<CatalogListUiState> {
  @override
  CatalogListUiState build() =>
      const CatalogListUiState(typeFilter: CatalogItemType.package);

  void setQuery(String value) {
    state = state.copyWith(query: value, page: 0);
  }

  void setTypeFilter(CatalogItemType? value) {
    state = state.copyWith(
      typeFilter: value,
      clearTypeFilter: value == null,
      page: 0,
    );
  }

  void setSort(CatalogListSort value) {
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
    final filtered = filterCatalogItemsByState(
      ref.read(catalogProvider),
      state,
    );
    if (filtered.isEmpty) {
      return 0;
    }
    return (filtered.length / CatalogListUiState.pageSize).ceil();
  }
}

final catalogListControllerProvider =
    NotifierProvider<CatalogListController, CatalogListUiState>(
      CatalogListController.new,
    );

/// Applies the query + type filter (no sorting or pagination).
List<CatalogItem> filterCatalogItemsByState(
  List<CatalogItem> items,
  CatalogListUiState state,
) {
  final query = state.query.trim();
  return items.where((item) {
    final matchesQuery = catalogItemMatchesQuery(item, query);
    final matchesType =
        state.typeFilter == null || item.type == state.typeFilter;
    return matchesQuery && matchesType;
  }).toList();
}

/// Whether [item] matches the trimmed [query] by name, category or type label.
bool catalogItemMatchesQuery(CatalogItem item, String query) {
  if (query.isEmpty) {
    return true;
  }
  final normalized = query.toLowerCase();
  return item.name.toLowerCase().contains(normalized) ||
      item.category.label.toLowerCase().contains(normalized) ||
      item.type.label.toLowerCase().contains(normalized);
}

/// Sorts catalog items according to the selected option.
List<CatalogItem> sortCatalogItems(
  List<CatalogItem> items,
  CatalogListSort sort,
) {
  final sorted = [...items];
  switch (sort) {
    case CatalogListSort.name:
      sorted.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
  }
  return sorted;
}

/// Immutable derived data used by the catalog list screen.
class CatalogListView {
  const CatalogListView({
    required this.pageItems,
    required this.totalFiltered,
    required this.totalPages,
  });

  /// Items of the current page.
  final List<CatalogItem> pageItems;

  /// Total of items in the filtered pool, before pagination.
  final int totalFiltered;

  /// Total page count for the active filters.
  final int totalPages;
}

/// Computes the page items shown by the catalog list.
CatalogListView computeCatalogListView({
  required List<CatalogItem> items,
  required CatalogListUiState state,
}) {
  final filtered = filterCatalogItemsByState(items, state);
  final sorted = sortCatalogItems(filtered, state.sort);

  final totalFiltered = sorted.length;
  final totalPages = totalFiltered == 0
      ? 0
      : (totalFiltered / CatalogListUiState.pageSize).ceil();

  final start = state.page * CatalogListUiState.pageSize;
  final end = (start + CatalogListUiState.pageSize).clamp(0, sorted.length);
  final pageItems = start >= sorted.length
      ? const <CatalogItem>[]
      : sorted.sublist(start, end);

  return CatalogListView(
    pageItems: pageItems,
    totalFiltered: totalFiltered,
    totalPages: totalPages,
  );
}
