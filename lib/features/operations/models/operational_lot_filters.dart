import 'operational_lot_status.dart';

/// Status filter applied to the operational lot list.
class OperationalLotFilters {
  const OperationalLotFilters({this.status});

  static const OperationalLotFilters empty = OperationalLotFilters();

  /// When set, only lots in this status are shown.
  final OperationalLotStatus? status;

  bool get isFiltering => status != null;

  OperationalLotFilters copyWith({
    OperationalLotStatus? status,
    bool clearStatus = false,
  }) {
    return OperationalLotFilters(
      status: clearStatus ? null : (status ?? this.status),
    );
  }
}
