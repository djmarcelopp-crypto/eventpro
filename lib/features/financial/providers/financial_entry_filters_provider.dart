import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/financial_entry_filters.dart';
import '../models/financial_entry_status.dart';
import '../models/financial_flow_kind.dart';
import 'financial_clock_provider.dart';

/// Filters applied to the financial entry list.
///
/// Starts on the current civic month — the approved behaviour — so the
/// indicators, the report and the list all describe the same window the moment
/// the module opens. The user can clear it to see every entry.
class FinancialEntryFiltersNotifier extends Notifier<FinancialEntryFilters> {
  @override
  FinancialEntryFilters build() {
    final now = ref.read(financialClockProvider)();
    return FinancialEntryFilters(
      periodStart: DateTime(now.year, now.month, 1),
      periodEnd: DateTime(now.year, now.month + 1, 0),
    );
  }

  void setPeriod({DateTime? start, DateTime? end}) {
    state = state.copyWith(
      periodStart: start,
      periodEnd: end,
      clearPeriodStart: start == null,
      clearPeriodEnd: end == null,
    );
  }

  void setKind(FinancialFlowKind? kind) {
    state = state.copyWith(kind: kind, clearKind: kind == null);
  }

  void setStatus(FinancialEntryStatus? status) {
    state = state.copyWith(status: status, clearStatus: status == null);
  }

  /// Applies one indicator as the active filter, clearing the competing
  /// dimension. The period is kept, so the cards and the table always share the
  /// same window.
  void applyIndicator({
    FinancialFlowKind? kind,
    FinancialEntryStatus? status,
  }) {
    state = state.copyWith(
      kind: kind,
      status: status,
      clearKind: kind == null,
      clearStatus: status == null,
    );
  }

  void clear() {
    state = FinancialEntryFilters.empty;
  }
}

final financialEntryFiltersProvider =
    NotifierProvider<FinancialEntryFiltersNotifier, FinancialEntryFilters>(
      FinancialEntryFiltersNotifier.new,
    );
