import 'play_revenue_forecast_contract.dart';

/// Immutable allowlisted PLAY projection of a "faturamento previsto".
///
/// **Definition (Product Owner, CP-6):** faturamento previsto is the sum of the
/// values of the **signed contracts** whose event falls inside the consulted
/// period. Approved quotes are *not* part of it (they belong to a future
/// "pipeline comercial" indicator) and issued invoices are *not* part of it
/// either (they are already-issued documentation). Financial stays out of the
/// assistant's read scope in this cycle.
///
/// Read-only: there is no command, mutation or write counterpart.
class PlayRevenueForecastProjection {
  PlayRevenueForecastProjection({
    required DateTime periodFrom,
    required DateTime periodTo,
    required List<PlayRevenueForecastContract> contracts,
    this.unpricedContractCount = 0,
    this.scanCapped = false,
  }) : periodFrom = _dateOnly(periodFrom),
       periodTo = _dateOnly(periodTo),
       contracts = List.unmodifiable(contracts);

  final DateTime periodFrom;
  final DateTime periodTo;

  /// The signed contracts with an event inside the period.
  final List<PlayRevenueForecastContract> contracts;

  /// Signed contracts inside the period whose value could not be resolved
  /// (missing quote, missing snapshot). Reported so a partial total is never
  /// presented as if it were complete.
  final int unpricedContractCount;

  /// True when the underlying scan hit its cap. The total is then a floor, and
  /// the reply says so instead of implying an exact figure.
  final bool scanCapped;

  int get signedContractCount => contracts.length;

  /// Sum of the signed contracts inside the period, in cents.
  int get totalCents =>
      contracts.fold<int>(0, (sum, contract) => sum + contract.totalCents);

  bool get isIncomplete => scanCapped || unpricedContractCount > 0;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
