import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/financial_entry.dart';
import '../models/financial_report_period.dart';
import '../models/financial_report_query.dart';
import '../utils/financial_report_period_resolver.dart';
import 'financial_clock_provider.dart';
import 'financial_entries_provider.dart';
import 'financial_entry_filters_provider.dart';

/// Single period shared by the indicators, the list and the report block.
///
/// The `De/Até` fields are the only source of truth: whatever the user selects
/// there — or clears with "Limpar" — is the window the report describes. The
/// preset chips of the RELATÓRIOS block are shortcuts that write to that same
/// window instead of opening a second, competing timeframe.
final financialReportPeriodProvider = Provider<FinancialReportPeriod>((ref) {
  final filters = ref.watch(financialEntryFiltersProvider);
  final entries = ref.watch(financialEntriesProvider).value;
  final clock = ref.watch(financialClockProvider);

  return FinancialReportPeriodResolver.resolveEffective(
    filterStart: filters.periodStart,
    filterEnd: filters.periodEnd,
    entryDates: [
      for (final FinancialEntry entry in entries ?? const <FinancialEntry>[])
        entry.date,
    ],
    clock: clock,
  );
});

/// Presentation state of the preset chips, derived from [financialReportPeriodProvider].
///
/// Deriving (instead of storing) guarantees the highlighted chip can never
/// disagree with the period actually rendered by the report.
final financialReportQueryProvider = Provider<FinancialReportQuery>((ref) {
  final period = ref.watch(financialReportPeriodProvider);
  final isCustom = period.kind == FinancialReportPeriodKind.custom;

  return FinancialReportQuery(
    kind: period.kind,
    customStart: isCustom ? period.start : null,
    customEnd: isCustom ? period.end : null,
  );
});
