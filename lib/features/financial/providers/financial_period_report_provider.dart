import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/financial_period_report.dart';
import 'financial_categories_provider.dart';
import 'financial_entries_provider.dart';
import 'financial_period_report_service_provider.dart';
import 'financial_report_query_provider.dart';

/// Period report for the window shared with the list filters.
///
/// The window comes from [financialReportPeriodProvider], which resolves the
/// `De/Até` fields (the module's single timeframe). Aggregation stays inside
/// [FinancialPeriodReportService] / [FinancialPeriodReportCalculator] —
/// widgets only present the result.
final financialPeriodReportProvider =
    Provider<AsyncValue<FinancialPeriodReport>>((ref) {
      final entriesAsync = ref.watch(financialEntriesProvider);
      final categoriesAsync = ref.watch(financialCategoriesProvider);
      final period = ref.watch(financialReportPeriodProvider);
      final service = ref.watch(financialPeriodReportServiceProvider);

      if (entriesAsync.hasError) {
        return AsyncValue.error(
          entriesAsync.error!,
          entriesAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (categoriesAsync.hasError) {
        return AsyncValue.error(
          categoriesAsync.error!,
          categoriesAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (!entriesAsync.hasValue || !categoriesAsync.hasValue) {
        return const AsyncValue.loading();
      }

      final report = service.buildForPeriod(
        period: period,
        entries: entriesAsync.value!,
        categories: categoriesAsync.value!,
      );
      return AsyncValue.data(report);
    });
