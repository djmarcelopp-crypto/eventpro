import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot_filters.dart';
import '../models/operational_lot_status.dart';

class OperationalLotFiltersNotifier extends Notifier<OperationalLotFilters> {
  @override
  OperationalLotFilters build() => OperationalLotFilters.empty;

  void setStatus(OperationalLotStatus? status) {
    state = state.copyWith(status: status, clearStatus: status == null);
  }

  void clear() {
    state = OperationalLotFilters.empty;
  }
}

final operationalLotFiltersProvider =
    NotifierProvider<OperationalLotFiltersNotifier, OperationalLotFilters>(
      OperationalLotFiltersNotifier.new,
    );
