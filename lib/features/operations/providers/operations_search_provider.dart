import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Search query for the operational lot list.
///
/// Kept separate from [OperationalLotFilters] so the presentation model
/// (FASE 3D) stays untouched. The query is applied over the fields the lot
/// entity actually snapshots: number, event name, client name and venue.
class OperationsSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }

  void clear() {
    state = '';
  }
}

final operationsSearchProvider =
    NotifierProvider<OperationsSearchNotifier, String>(
      OperationsSearchNotifier.new,
    );
