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
    this.unpricedInPeriodCount = 0,
    this.undatedContractCount = 0,
    this.scanCapped = false,
  }) : periodFrom = _dateOnly(periodFrom),
       periodTo = _dateOnly(periodTo),
       contracts = List.unmodifiable(contracts);

  final DateTime periodFrom;
  final DateTime periodTo;

  /// The signed contracts with an event inside the period.
  final List<PlayRevenueForecastContract> contracts;

  /// Signed contracts whose event **is inside the period** but whose value could
  /// not be resolved (missing originating quote). They belong to the answer and
  /// are missing from it, so the total is a floor until the value is found.
  ///
  /// Deliberately separate from [undatedContractCount]: this one is known to
  /// belong to the period, the other one cannot be placed in time at all.
  final int unpricedInPeriodCount;

  /// Signed contracts with no frozen event date, so they cannot be placed in the
  /// consulted period. They *may or may not* belong to it — which is exactly why
  /// they are reported instead of silently ignored or silently included.
  final int undatedContractCount;

  /// True when the underlying scan hit its cap. The total is then a floor, and
  /// the reply says so instead of implying an exact figure.
  final bool scanCapped;

  int get signedContractCount => contracts.length;

  /// Sum of the signed contracts inside the period, in cents.
  int get totalCents =>
      contracts.fold<int>(0, (sum, contract) => sum + contract.totalCents);

  /// `true` when the total on screen is not the whole story, whatever the
  /// reason: an unresolved value, an undated contract or a capped scan.
  bool get isIncomplete =>
      scanCapped || unpricedInPeriodCount > 0 || undatedContractCount > 0;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
