import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'filtered_operational_lots_provider.dart';
import 'operational_lot_filters_provider.dart';
import 'operational_lot_list_controller.dart';

/// Page items plus pagination metadata for the operational lot list.
///
/// Derived from the filtered pool and the page state held by
/// [operationalLotListControllerProvider]. Exposes `totalFiltered`
/// (contagem) and `totalPages` for the list UI.
final operationalLotListViewProvider =
    Provider<AsyncValue<OperationalLotListView>>((ref) {
      final filters = ref.watch(operationalLotFiltersProvider);
      final state = ref.watch(operationalLotListControllerProvider);
      return ref
          .watch(filteredOperationalLotsProvider)
          .whenData(
            (items) => computeOperationalLotListView(
              items: items,
              filters: filters,
              state: state,
            ),
          );
    });

/// Total number of lots after applying the active status filter.
final operationalLotsCountProvider = Provider<AsyncValue<int>>((ref) {
  return ref
      .watch(filteredOperationalLotsProvider)
      .whenData((items) => items.length);
});
