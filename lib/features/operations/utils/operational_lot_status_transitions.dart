import '../models/operational_lot_status.dart';

/// Single source of truth for [OperationalLotStatus] transitions.
///
/// Used by the lot service (planned for a later checkpoint). UI and services
/// must not redefine this matrix.
abstract class OperationalLotStatusTransitions {
  /// Happy-path forward edges (cancel is handled separately).
  static const Map<OperationalLotStatus, Set<OperationalLotStatus>>
      forwardTransitions = {
    OperationalLotStatus.planned: {
      OperationalLotStatus.preparing,
      OperationalLotStatus.cancelled,
    },
    OperationalLotStatus.preparing: {
      OperationalLotStatus.ready,
      OperationalLotStatus.cancelled,
    },
    OperationalLotStatus.ready: {
      OperationalLotStatus.inOperation,
    },
    OperationalLotStatus.inOperation: {
      OperationalLotStatus.returning,
    },
    OperationalLotStatus.returning: {
      OperationalLotStatus.review,
    },
    OperationalLotStatus.review: {
      OperationalLotStatus.finalized,
    },
    OperationalLotStatus.finalized: {},
    OperationalLotStatus.cancelled: {},
  };

  /// Cancel is only allowed before the operation leaves the warehouse.
  static const Set<OperationalLotStatus> cancellableStatuses = {
    OperationalLotStatus.planned,
    OperationalLotStatus.preparing,
  };

  static bool canTransition(
    OperationalLotStatus from,
    OperationalLotStatus to,
  ) {
    if (from == to) {
      return false;
    }
    if (to == OperationalLotStatus.cancelled) {
      return cancellableStatuses.contains(from);
    }
    if (from == OperationalLotStatus.cancelled ||
        from == OperationalLotStatus.finalized) {
      return false;
    }
    return forwardTransitions[from]?.contains(to) ?? false;
  }

  /// Forward-only enforcement: any target "behind" the current status in the
  /// linear flow is considered a regression.
  static bool wouldRegress(
    OperationalLotStatus from,
    OperationalLotStatus to,
  ) {
    const order = <OperationalLotStatus, int>{
      OperationalLotStatus.planned: 0,
      OperationalLotStatus.preparing: 1,
      OperationalLotStatus.ready: 2,
      OperationalLotStatus.inOperation: 3,
      OperationalLotStatus.returning: 4,
      OperationalLotStatus.review: 5,
      OperationalLotStatus.finalized: 6,
    };
    final fromOrder = order[from];
    final toOrder = order[to];
    if (fromOrder == null || toOrder == null) {
      return false;
    }
    return toOrder < fromOrder;
  }
}
