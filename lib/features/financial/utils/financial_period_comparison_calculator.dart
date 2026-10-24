import '../models/financial_entry.dart';
import '../models/financial_entry_filters.dart';
import '../models/financial_global_summary.dart';
import '../models/financial_period_comparison.dart';
import '../models/financial_report_period.dart';
import 'financial_entry_filter.dart';
import 'financial_global_summary_calculator.dart';

/// Pure builder for [FinancialPeriodComparison].
///
/// The previous window has exactly the same number of days as the selected
/// period and ends the day before it starts, so both sides of the comparison
/// cover equivalent spans. Every money aggregation reuses
/// [FinancialGlobalSummaryCalculator]; this class never sums amounts itself.
abstract class FinancialPeriodComparisonCalculator {
  static FinancialPeriodComparison calculate({
    required FinancialReportPeriod period,
    required List<FinancialEntry> entries,
  }) {
    final previousPeriod = previousPeriodFor(period);

    return FinancialPeriodComparison(
      period: period,
      previousPeriod: previousPeriod,
      current: _summaryFor(entries, period),
      previous: _summaryFor(entries, previousPeriod),
    );
  }

  /// Equivalent window immediately before [period].
  ///
  /// Inclusive bounds: a 31-day month is compared against the 31 days that end
  /// on the day before it starts.
  static FinancialReportPeriod previousPeriodFor(FinancialReportPeriod period) {
    final lengthInDays =
        period.end.difference(period.start).inDays + 1;
    final previousEnd = DateTime(
      period.start.year,
      period.start.month,
      period.start.day,
    ).subtract(const Duration(days: 1));
    final previousStart = previousEnd.subtract(
      Duration(days: lengthInDays - 1),
    );

    return FinancialReportPeriod(
      kind: FinancialReportPeriodKind.custom,
      start: previousStart,
      end: previousEnd,
    );
  }

  static FinancialGlobalSummary _summaryFor(
    List<FinancialEntry> entries,
    FinancialReportPeriod period,
  ) {
    final window = FinancialEntryFilter.apply(
      entries,
      FinancialEntryFilters(
        periodStart: period.start,
        periodEnd: period.end,
      ),
    );
    return FinancialGlobalSummaryCalculator.calculate(window);
  }
}
