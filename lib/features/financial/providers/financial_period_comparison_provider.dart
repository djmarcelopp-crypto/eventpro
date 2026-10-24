import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/financial_period_comparison.dart';
import '../models/financial_report_period.dart';
import '../utils/financial_period_comparison_calculator.dart';
import 'financial_entries_provider.dart';
import 'financial_entry_filters_provider.dart';

/// Comparison of the indicators against the equivalent previous window.
///
/// Follows the SAME period as the list filters, so the cards, the list and the
/// totals always describe the same timeframe. When no period is selected (the
/// user cleared the filters), it resolves to `null` and the UI shows a neutral
/// dash instead of a fabricated comparison.
final financialPeriodComparisonProvider =
    Provider<AsyncValue<FinancialPeriodComparison?>>((ref) {
      final filters = ref.watch(financialEntryFiltersProvider);
      final start = filters.periodStart;
      final end = filters.periodEnd;

      if (start == null || end == null) {
        return const AsyncValue.data(null);
      }

      final entriesAsync = ref.watch(financialEntriesProvider);
      return entriesAsync.whenData((entries) {
        return FinancialPeriodComparisonCalculator.calculate(
          period: FinancialReportPeriod(
            kind: FinancialReportPeriodKind.custom,
            start: DateTime(start.year, start.month, start.day),
            end: DateTime(end.year, end.month, end.day),
          ),
          entries: entries,
        );
      });
    });
