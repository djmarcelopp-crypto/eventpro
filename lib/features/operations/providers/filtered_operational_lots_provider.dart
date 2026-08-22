import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot.dart';
import '../models/operational_lot_filters.dart';
import 'operational_lot_filters_provider.dart';
import 'operational_lots_provider.dart';
import 'operations_search_provider.dart';

/// Lots of the pool filtered by the active status filter and the search
/// query.
///
/// The search only matches fields the lot entity actually snapshots
/// (`number`, `eventName`, `clientName`, `venueName`) — no fictitious
/// criteria.
final filteredOperationalLotsProvider =
    Provider<AsyncValue<List<OperationalLot>>>((ref) {
      final filters = ref.watch(operationalLotFiltersProvider);
      final query = ref.watch(operationsSearchProvider).trim().toLowerCase();
      return ref.watch(operationalLotsProvider).whenData(
            (lots) => _applyFilters(lots, filters, query),
          );
    });

List<OperationalLot> _applyFilters(
  List<OperationalLot> lots,
  OperationalLotFilters filters,
  String query,
) {
  return [
    for (final lot in lots)
      if (_matchesStatus(lot, filters) && _matchesQuery(lot, query)) lot,
  ];
}

bool _matchesStatus(OperationalLot lot, OperationalLotFilters filters) {
  final status = filters.status;
  return status == null || lot.status == status;
}

bool _matchesQuery(OperationalLot lot, String query) {
  if (query.isEmpty) {
    return true;
  }
  return lot.number.toLowerCase().contains(query) ||
      (lot.eventName?.toLowerCase().contains(query) ?? false) ||
      (lot.clientName?.toLowerCase().contains(query) ?? false) ||
      (lot.venueName?.toLowerCase().contains(query) ?? false);
}
