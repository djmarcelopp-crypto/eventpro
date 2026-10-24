import '../models/financial_report_period.dart';

/// Resolves a [FinancialReportPeriodKind] into an inclusive civil-date window.
///
/// Uses an injectable [clock] — never calls [DateTime.now] directly — so
/// month/year presets stay deterministic in tests.
abstract class FinancialReportPeriodResolver {
  static FinancialReportPeriod resolve({
    required FinancialReportPeriodKind kind,
    DateTime? customStart,
    DateTime? customEnd,
    DateTime Function()? clock,
  }) {
    final now = (clock ?? DateTime.now)();
    final today = DateTime(now.year, now.month, now.day);

    switch (kind) {
      case FinancialReportPeriodKind.currentMonth:
        final start = DateTime(today.year, today.month, 1);
        final end = DateTime(today.year, today.month + 1, 0);
        return FinancialReportPeriod(kind: kind, start: start, end: end);
      case FinancialReportPeriodKind.currentYear:
        return FinancialReportPeriod(
          kind: kind,
          start: DateTime(today.year, 1, 1),
          end: DateTime(today.year, 12, 31),
        );
      case FinancialReportPeriodKind.custom:
        if (customStart == null || customEnd == null) {
          throw ArgumentError(
            'customStart and customEnd are required for '
            'FinancialReportPeriodKind.custom',
          );
        }
        final start = DateTime(
          customStart.year,
          customStart.month,
          customStart.day,
        );
        final end = DateTime(customEnd.year, customEnd.month, customEnd.day);
        if (end.isBefore(start)) {
          throw ArgumentError('customEnd must be on or after customStart');
        }
        return FinancialReportPeriod(kind: kind, start: start, end: end);
    }
  }

  /// Effective report window for the axis that the list filters control.
  ///
  /// The panel must never describe a different timeframe than the indicators
  /// above it: the report follows the `De/Até` window, and when that window is
  /// open ("Limpar") it follows the span of the existing entries. Only when
  /// there is nothing to measure does it fall back to the current civil month.
  static FinancialReportPeriod resolveEffective({
    required DateTime? filterStart,
    required DateTime? filterEnd,
    required List<DateTime> entryDates,
    DateTime Function()? clock,
  }) {
    final now = (clock ?? DateTime.now)();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(today.year, today.month, 1);
    final monthEnd = DateTime(today.year, today.month + 1, 0);

    var start = filterStart == null ? null : _dateOnly(filterStart);
    var end = filterEnd == null ? null : _dateOnly(filterEnd);

    if (start == null && end == null) {
      if (entryDates.isEmpty) {
        return FinancialReportPeriod(
          kind: FinancialReportPeriodKind.currentMonth,
          start: monthStart,
          end: monthEnd,
        );
      }
      final span = _spanOf(entryDates);
      return FinancialReportPeriod(
        kind: FinancialReportPeriodKind.custom,
        start: span.$1,
        end: span.$2,
      );
    }

    if (start == null || end == null) {
      if (entryDates.isEmpty) {
        start ??= monthStart;
        end ??= monthEnd;
      } else {
        final span = _spanOf(entryDates);
        start ??= span.$1;
        end ??= span.$2;
      }
    }

    if (end.isBefore(start)) {
      final swapped = start;
      start = end;
      end = swapped;
    }

    return FinancialReportPeriod(
      kind: _kindFor(start, end, today),
      start: start,
      end: end,
    );
  }

  static FinancialReportPeriodKind _kindFor(
    DateTime start,
    DateTime end,
    DateTime today,
  ) {
    if (start == DateTime(today.year, today.month, 1) &&
        end == DateTime(today.year, today.month + 1, 0)) {
      return FinancialReportPeriodKind.currentMonth;
    }
    if (start == DateTime(today.year, 1, 1) &&
        end == DateTime(today.year, 12, 31)) {
      return FinancialReportPeriodKind.currentYear;
    }
    return FinancialReportPeriodKind.custom;
  }

  static (DateTime, DateTime) _spanOf(List<DateTime> dates) {
    final sorted = dates.map(_dateOnly).toList()..sort();
    return (sorted.first, sorted.last);
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
