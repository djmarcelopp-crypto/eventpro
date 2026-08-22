import 'operational_lot.dart';
import 'operational_lot_status.dart';

/// Aggregate counts of [OperationalLot]s by status — used by the operations
/// summary cards. Pure Dart, computed from a list of lots.
class OperationalLotSummary {
  const OperationalLotSummary({
    this.planned = 0,
    this.preparing = 0,
    this.ready = 0,
    this.inOperation = 0,
    this.returning = 0,
    this.review = 0,
    this.finalized = 0,
    this.cancelled = 0,
  });

  factory OperationalLotSummary.fromLots(Iterable<OperationalLot> lots) {
    var planned = 0;
    var preparing = 0;
    var ready = 0;
    var inOperation = 0;
    var returning = 0;
    var review = 0;
    var finalized = 0;
    var cancelled = 0;
    for (final lot in lots) {
      final status = lot.status;
      switch (status) {
        case OperationalLotStatus.planned:
          planned++;
        case OperationalLotStatus.preparing:
          preparing++;
        case OperationalLotStatus.ready:
          ready++;
        case OperationalLotStatus.inOperation:
          inOperation++;
        case OperationalLotStatus.returning:
          returning++;
        case OperationalLotStatus.review:
          review++;
        case OperationalLotStatus.finalized:
          finalized++;
        case OperationalLotStatus.cancelled:
          cancelled++;
      }
    }
    return OperationalLotSummary(
      planned: planned,
      preparing: preparing,
      ready: ready,
      inOperation: inOperation,
      returning: returning,
      review: review,
      finalized: finalized,
      cancelled: cancelled,
    );
  }

  final int planned;
  final int preparing;
  final int ready;
  final int inOperation;
  final int returning;
  final int review;
  final int finalized;
  final int cancelled;

  int get total =>
      planned +
      preparing +
      ready +
      inOperation +
      returning +
      review +
      finalized +
      cancelled;

  int countFor(OperationalLotStatus status) {
    return switch (status) {
      OperationalLotStatus.planned => planned,
      OperationalLotStatus.preparing => preparing,
      OperationalLotStatus.ready => ready,
      OperationalLotStatus.inOperation => inOperation,
      OperationalLotStatus.returning => returning,
      OperationalLotStatus.review => review,
      OperationalLotStatus.finalized => finalized,
      OperationalLotStatus.cancelled => cancelled,
    };
  }
}
