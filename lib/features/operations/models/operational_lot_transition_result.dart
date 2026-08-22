import 'operational_lot.dart';
import 'operational_lot_status.dart';

/// Outcome of a status transition on an [OperationalLot].
enum OperationalLotTransitionStatus {
  success,
  invalidTransition,
  notFound,
  failure,
}

/// Result of `OperationalLotService.transition`.
class OperationalLotTransitionResult {
  const OperationalLotTransitionResult._({
    required this.status,
    this.lot,
    this.from,
    this.to,
    this.message,
  });

  factory OperationalLotTransitionResult.success(
    OperationalLot lot,
    OperationalLotStatus from,
    OperationalLotStatus to,
  ) {
    return OperationalLotTransitionResult._(
      status: OperationalLotTransitionStatus.success,
      lot: lot,
      from: from,
      to: to,
    );
  }

  factory OperationalLotTransitionResult.invalidTransition(
    OperationalLotStatus from,
    OperationalLotStatus to,
  ) {
    return OperationalLotTransitionResult._(
      status: OperationalLotTransitionStatus.invalidTransition,
      from: from,
      to: to,
      message:
          'Transição de ${from.label} para ${to.label} não é permitida.',
    );
  }

  factory OperationalLotTransitionResult.notFound() {
    return const OperationalLotTransitionResult._(
      status: OperationalLotTransitionStatus.notFound,
    );
  }

  factory OperationalLotTransitionResult.failure() {
    return const OperationalLotTransitionResult._(
      status: OperationalLotTransitionStatus.failure,
    );
  }

  final OperationalLotTransitionStatus status;
  final OperationalLot? lot;
  final OperationalLotStatus? from;
  final OperationalLotStatus? to;
  final String? message;

  bool get isSuccess => status == OperationalLotTransitionStatus.success;
}
