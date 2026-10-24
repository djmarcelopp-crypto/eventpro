import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/providers/financial_entry_filters_provider.dart';
import 'package:eventpro/features/financial/providers/financial_filtered_entries_provider.dart';
import 'package:eventpro/features/financial/providers/financial_period_summary_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'financial_test_helpers.dart';

/// Composition of the approved Financeiro panel: indicators that filter,
/// comparison against the previous period, table of entries and the activity
/// feed — all fed by the real providers.
void main() {
  final createdAt = DateTime(2026, 8, 1, 9);

  FinancialEntry buildEntry({
    required String id,
    required String description,
    FinancialFlowKind kind = FinancialFlowKind.expense,
    FinancialEntryStatus status = FinancialEntryStatus.pending,
    int amountCents = 10000,
    String categoryId = 'cat-expense',
    DateTime? date,
    DateTime? paidAt,
    String? reversesEntryId,
  }) {
    return FinancialEntry(
      id: id,
      kind: kind,
      description: description,
      amountCents: amountCents,
      date: date ?? DateTime(2026, 8, 5),
      categoryId: categoryId,
      status: status,
      paidAt: paidAt,
      reversesEntryId: reversesEntryId,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  testWidgets('opens on the current month and shows the comparison', (
    tester,
  ) async {
    final container = await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [
        buildEntry(
          id: 'in',
          description: 'Sinal de agosto',
          kind: FinancialFlowKind.income,
          categoryId: 'cat-income',
          status: FinancialEntryStatus.paid,
          amountCents: 200000,
        ),
        // Same amount one month earlier: gives the comparison a real base.
        buildEntry(
          id: 'prev',
          description: 'Sinal de julho',
          kind: FinancialFlowKind.income,
          categoryId: 'cat-income',
          status: FinancialEntryStatus.paid,
          amountCents: 200000,
          date: DateTime(2026, 7, 5),
        ),
      ],
    );

    final filters = container.read(financialEntryFiltersProvider);
    expect(filters.periodStart, DateTime(2026, 8, 1));
    expect(filters.periodEnd, DateTime(2026, 8, 31));

    // Comparison line is rendered next to the "vs. período anterior" label.
    expect(find.text('vs. período anterior'), findsNWidgets(4));
  });

  testWidgets('income indicator applies the income filter', (tester) async {
    final container = await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [
        buildEntry(
          id: 'in',
          description: 'Receita',
          kind: FinancialFlowKind.income,
          categoryId: 'cat-income',
          status: FinancialEntryStatus.paid,
        ),
        buildEntry(id: 'out', description: 'Despesa'),
      ],
    );

    await tester.tap(find.byKey(const Key('financial_summary_income')));
    await tester.pumpAndSettle();

    final filters = container.read(financialEntryFiltersProvider);
    expect(filters.kind, FinancialFlowKind.income);
    expect(filters.status, isNull);
    // Period is preserved so cards and table stay in one window.
    expect(filters.periodStart, DateTime(2026, 8, 1));
  });

  testWidgets('indicators keep describing the whole period while filtering', (
    tester,
  ) async {
    final container = await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [
        buildEntry(
          id: 'in',
          description: 'Receita',
          kind: FinancialFlowKind.income,
          categoryId: 'cat-income',
          status: FinancialEntryStatus.paid,
          amountCents: 50000,
        ),
        buildEntry(id: 'out', description: 'Despesa', amountCents: 10000),
      ],
    );

    container
        .read(financialEntryFiltersProvider.notifier)
        .applyIndicator(kind: FinancialFlowKind.income);
    await tester.pumpAndSettle();

    // The list narrows to income only…
    final filtered = container.read(financialFilteredEntriesProvider).value!;
    expect(filtered, hasLength(1));

    // …but the cards still expose the full composition of the period, so the
    // user can switch to another indicator instead of facing zeroed cards.
    final summary = container.read(financialPeriodSummaryProvider).value!;
    expect(summary.totalIncomeCents, 50000);
    expect(summary.totalExpenseCents, 10000);
    expect(summary.balanceCents, 40000);
  });

  testWidgets('pending indicator applies the pending status filter', (
    tester,
  ) async {
    final container = await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [buildEntry(id: 'out', description: 'Despesa pendente')],
    );

    await tester.tap(find.byKey(const Key('financial_summary_pending')));
    await tester.pumpAndSettle();

    final filters = container.read(financialEntryFiltersProvider);
    expect(filters.status, FinancialEntryStatus.pending);
    expect(filters.kind, isNull);
  });

  testWidgets('balance indicator clears the flow and status narrowing', (
    tester,
  ) async {
    final container = await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [buildEntry(id: 'out', description: 'Despesa')],
    );

    container
        .read(financialEntryFiltersProvider.notifier)
        .applyIndicator(
          kind: FinancialFlowKind.expense,
          status: FinancialEntryStatus.paid,
        );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('financial_summary_balance')));
    await tester.pumpAndSettle();

    final filters = container.read(financialEntryFiltersProvider);
    expect(filters.kind, isNull);
    expect(filters.status, isNull);
    expect(filters.periodStart, DateTime(2026, 8, 1));
  });

  testWidgets('wide layout renders the entries table with all columns', (
    tester,
  ) async {
    await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [
        buildEntry(
          id: 'in',
          description: 'Sinal do evento',
          kind: FinancialFlowKind.income,
          categoryId: 'cat-income',
          status: FinancialEntryStatus.paid,
          amountCents: 200000,
        ),
      ],
    );

    expect(find.byKey(const Key('financial_entries_table')), findsOneWidget);
    for (final header in [
      'DATA',
      'DESCRIÇÃO',
      'CATEGORIA',
      'STATUS',
      'VALOR',
    ]) {
      expect(find.text(header), findsOneWidget);
    }
    expect(find.text('Sinal do evento'), findsOneWidget);
    expect(find.byKey(const Key('financial_entry_list')), findsOneWidget);
  });

  testWidgets('narrow layout falls back to the card list without overflow', (
    tester,
  ) async {
    await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [
        buildEntry(id: 'in', description: 'Sinal do evento'),
        buildEntry(id: 'out', description: 'Aluguel do salão'),
      ],
    );

    await tester.binding.setSurfaceSize(const Size(760, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('financial_entries_table')), findsNothing);
    expect(find.byKey(const Key('financial_entry_list')), findsOneWidget);
    expect(find.text('Sinal do evento'), findsOneWidget);
  });

  testWidgets('activity panel shows real entry events, newest first', (
    tester,
  ) async {
    await pumpFinancialApp(
      tester,
      clock: () => DateTime(2026, 8, 17),
      entries: [
        buildEntry(
          id: 'paid',
          description: 'Receita quitada',
          kind: FinancialFlowKind.income,
          categoryId: 'cat-income',
          status: FinancialEntryStatus.paid,
          amountCents: 50000,
          paidAt: DateTime(2026, 8, 12, 14, 30),
        ),
      ],
    );

    final panel = find.byKey(const Key('financial_activity_panel'));
    expect(panel, findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Lançamento quitado'),
      find.byKey(const Key('financial_scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lançamento quitado'), findsOneWidget);
    expect(find.text('Lançamento registrado'), findsOneWidget);
  });

  testWidgets(
    'empty month shows the filtered empty state with a clear action',
    (tester) async {
      await pumpFinancialApp(
        tester,
        clock: () => DateTime(2026, 8, 17),
        // Entry outside the current month: the default window has no data.
        entries: [
          buildEntry(
            id: 'old',
            description: 'Lançamento antigo',
            date: DateTime(2025, 3, 4),
          ),
        ],
      );

      final scrollable = find.byKey(const Key('financial_scroll'));
      await tester.dragUntilVisible(
        find.text('Nenhum lançamento com esses filtros'),
        scrollable,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('financial_empty_clear_filters')),
        findsOneWidget,
      );
    },
  );
}
