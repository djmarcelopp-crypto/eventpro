/// Variation of a single indicator between the selected period and the
/// immediately preceding period of the same length.
///
/// Pure value object: no Flutter, no formatting. The percentage is `null`
/// whenever it cannot be expressed meaningfully (no previous base), so the UI
/// can show a neutral dash instead of inventing `0%` or an infinite value.
class FinancialIndicatorDelta {
  const FinancialIndicatorDelta({
    required this.currentCents,
    required this.previousCents,
  });

  /// Indicator value inside the selected period.
  final int currentCents;

  /// Indicator value inside the equivalent previous period.
  final int previousCents;

  int get differenceCents => currentCents - previousCents;

  bool get isFlat => differenceCents == 0;

  bool get isUp => differenceCents > 0;

  bool get hasPreviousBase => previousCents != 0;

  /// Relative change, in percent, or `null` when there is no previous base.
  ///
  /// Uses `previousCents.abs()` as denominator so a negative balance (which is
  /// legitimate for the balance indicator) still yields a signed percentage
  /// that matches the direction of [differenceCents].
  double? get percentChange {
    if (!hasPreviousBase) {
      return null;
    }
    return differenceCents / previousCents.abs() * 100;
  }
}
