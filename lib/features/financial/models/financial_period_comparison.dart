import 'financial_global_summary.dart';
import 'financial_indicator_delta.dart';
import 'financial_report_period.dart';

/// Comparison between the selected period and the immediately preceding one.
///
/// Produced by `FinancialPeriodComparisonCalculator` from the same real entry
/// set used by the screen. Carries only deltas — the indicator values
/// themselves stay in [FinancialGlobalSummary].
class FinancialPeriodComparison {
  const FinancialPeriodComparison({
    required this.period,
    required this.previousPeriod,
    required this.current,
    required this.previous,
  });

  /// Period currently selected on screen.
  final FinancialReportPeriod period;

  /// Equivalent window immediately before [period], used as the base.
  final FinancialReportPeriod previousPeriod;

  final FinancialGlobalSummary current;
  final FinancialGlobalSummary previous;

  FinancialIndicatorDelta get income => FinancialIndicatorDelta(
    currentCents: current.totalIncomeCents,
    previousCents: previous.totalIncomeCents,
  );

  FinancialIndicatorDelta get expense => FinancialIndicatorDelta(
    currentCents: current.totalExpenseCents,
    previousCents: previous.totalExpenseCents,
  );

  FinancialIndicatorDelta get balance => FinancialIndicatorDelta(
    currentCents: current.balanceCents,
    previousCents: previous.balanceCents,
  );

  FinancialIndicatorDelta get pending => FinancialIndicatorDelta(
    currentCents: current.pendingCents,
    previousCents: previous.pendingCents,
  );
}
