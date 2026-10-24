import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/financial_entry_filters.dart';
import '../models/financial_global_summary.dart';
import '../utils/financial_entry_filter.dart';
import '../utils/financial_global_summary_calculator.dart';
import 'financial_entries_provider.dart';
import 'financial_entry_filters_provider.dart';

/// Indicators of the selected **period**, ignoring the kind/status narrowing.
///
/// The summary cards must keep describing all four indicators at once: if they
/// followed the flow filter, tapping "Receitas" would zero the other three
/// cards and leave no way back. The list keeps using
/// `financialGlobalSummaryProvider`, which does apply every filter.
final financialPeriodSummaryProvider =
    Provider<AsyncValue<FinancialGlobalSummary>>((ref) {
      final filters = ref.watch(financialEntryFiltersProvider);
      final entriesAsync = ref.watch(financialEntriesProvider);

      return entriesAsync.whenData((entries) {
        final window = FinancialEntryFilter.apply(
          entries,
          FinancialEntryFilters(
            periodStart: filters.periodStart,
            periodEnd: filters.periodEnd,
          ),
        );
        return FinancialGlobalSummaryCalculator.calculate(window);
      });
    });
