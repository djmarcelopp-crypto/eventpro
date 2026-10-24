import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/models/financial_report_period.dart';
import 'package:eventpro/features/financial/utils/financial_period_comparison_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime(2026, 1, 1);

  FinancialEntry entry({
    required String id,
    required DateTime date,
    FinancialFlowKind kind = FinancialFlowKind.expense,
    FinancialEntryStatus status = FinancialEntryStatus.paid,
    int amountCents = 10000,
  }) {
    return FinancialEntry(
      id: id,
      kind: kind,
      description: 'Entrada $id',
      amountCents: amountCents,
      date: date,
      categoryId: 'cat-1',
      status: status,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  group('FinancialPeriodComparisonCalculator', () {
    test('previous window has the same length and ends the day before', () {
      final period = FinancialReportPeriod(
        kind: FinancialReportPeriodKind.custom,
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 31),
      );

      final previous = FinancialPeriodComparisonCalculator.previousPeriodFor(
        period,
      );

      expect(previous.end, DateTime(2026, 9, 30));
      expect(previous.start, DateTime(2026, 8, 31));
      expect(
        previous.end.difference(previous.start).inDays + 1,
        period.end.difference(period.start).inDays + 1,
      );
    });

    test('handles a short month without drifting', () {
      final period = FinancialReportPeriod(
        kind: FinancialReportPeriodKind.custom,
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31),
      );

      final previous = FinancialPeriodComparisonCalculator.previousPeriodFor(
        period,
      );

      expect(previous.end, DateTime(2026, 2, 28));
      // 31 days ending on Feb 28 → starts on Jan 29 (equivalent length).
      expect(previous.start, DateTime(2026, 1, 29));
    });

    test('compares only entries inside each window', () {
      final comparison = FinancialPeriodComparisonCalculator.calculate(
        period: FinancialReportPeriod(
          kind: FinancialReportPeriodKind.custom,
          start: DateTime(2026, 10, 1),
          end: DateTime(2026, 10, 31),
        ),
        entries: [
          // current window
          entry(
            id: 'cur-in',
            date: DateTime(2026, 10, 5),
            kind: FinancialFlowKind.income,
            amountCents: 30000,
          ),
          entry(id: 'cur-out', date: DateTime(2026, 10, 6), amountCents: 10000),
          // previous equivalent window
          entry(
            id: 'prev-in',
            date: DateTime(2026, 9, 10),
            kind: FinancialFlowKind.income,
            amountCents: 15000,
          ),
          // far outside — must be ignored by both sides
          entry(
            id: 'old',
            date: DateTime(2025, 1, 1),
            kind: FinancialFlowKind.income,
            amountCents: 999999,
          ),
        ],
      );

      expect(comparison.current.totalIncomeCents, 30000);
      expect(comparison.current.totalExpenseCents, 10000);
      expect(comparison.previous.totalIncomeCents, 15000);
      expect(comparison.previous.totalExpenseCents, 0);

      expect(comparison.income.percentChange, 100.0);
      expect(comparison.expense.percentChange, isNull);
      expect(comparison.balance.currentCents, 20000);
      expect(comparison.balance.previousCents, 15000);
    });

    test('percentage is null when the previous base is zero', () {
      final comparison = FinancialPeriodComparisonCalculator.calculate(
        period: FinancialReportPeriod(
          kind: FinancialReportPeriodKind.custom,
          start: DateTime(2026, 1, 1),
          end: DateTime(2026, 1, 31),
        ),
        entries: [
          entry(
            id: 'only',
            date: DateTime(2026, 1, 3),
            kind: FinancialFlowKind.income,
            amountCents: 5000,
          ),
        ],
      );

      expect(comparison.previous.totalIncomeCents, 0);
      expect(comparison.income.hasPreviousBase, isFalse);
      expect(comparison.income.percentChange, isNull);
    });

    test('pending uses the pending amounts of each window', () {
      final comparison = FinancialPeriodComparisonCalculator.calculate(
        period: FinancialReportPeriod(
          kind: FinancialReportPeriodKind.custom,
          start: DateTime(2026, 5, 1),
          end: DateTime(2026, 5, 31),
        ),
        entries: [
          entry(
            id: 'cur-pending',
            date: DateTime(2026, 5, 4),
            status: FinancialEntryStatus.pending,
            amountCents: 7000,
          ),
          entry(
            id: 'prev-pending',
            date: DateTime(2026, 4, 4),
            status: FinancialEntryStatus.pending,
            amountCents: 7000,
          ),
        ],
      );

      expect(comparison.pending.currentCents, 7000);
      expect(comparison.pending.previousCents, 7000);
      expect(comparison.pending.isFlat, isTrue);
      expect(comparison.pending.percentChange, 0.0);
    });
  });
}
