import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_date_field.dart';
import '../models/financial_category_total.dart';
import '../models/financial_period_report.dart';
import '../models/financial_report_period.dart';
import '../providers/financial_clock_provider.dart';
import '../providers/financial_entry_filters_provider.dart';
import '../providers/financial_period_report_provider.dart';
import '../providers/financial_report_query_provider.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_category_donut.dart';
import 'financial_monthly_evolution_chart.dart';
import 'financial_palette.dart';

/// Report block of the Financeiro panel: presets, the period window, the
/// indicator strip and the two charts, following the approved reference.
class FinancialReportPanel extends ConsumerWidget {
  const FinancialReportPanel({super.key});

  static const _monthLabels = [
    'Jan',
    'Fev',
    'Mar',
    'Abr',
    'Mai',
    'Jun',
    'Jul',
    'Ago',
    'Set',
    'Out',
    'Nov',
    'Dez',
  ];

  Future<void> _pickCustomPeriod(BuildContext context, WidgetRef ref) async {
    final filters = ref.read(financialEntryFiltersProvider);
    final now = ref.read(financialClockProvider)();
    final start = await showAppDatePicker(
      context: context,
      initialDate: filters.periodStart ?? DateTime(now.year, now.month, 1),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Início do período',
    );
    if (start == null || !context.mounted) {
      return;
    }
    final end = await showAppDatePicker(
      context: context,
      initialDate: filters.periodEnd ?? start,
      firstDate: start,
      lastDate: DateTime(2100),
      helpText: 'Fim do período',
    );
    if (end == null) {
      return;
    }
    // The chips only move the shared `De/Até` window; the report has no
    // separate timeframe of its own.
    ref
        .read(financialEntryFiltersProvider.notifier)
        .setPeriod(start: start, end: end);
  }

  /// Writes a preset straight into the shared period window.
  void _selectPreset(WidgetRef ref, {required DateTime start, required DateTime end}) {
    ref
        .read(financialEntryFiltersProvider.notifier)
        .setPeriod(start: start, end: end);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(financialReportQueryProvider);
    final reportAsync = ref.watch(financialPeriodReportProvider);
    final now = ref.watch(financialClockProvider)();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 0);

    return Container(
      key: const Key('financial_report_panel'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: FinancialPalette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FinancialPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PanelTitle('RELATÓRIOS'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PresetChip(
                key: const Key('financial_report_preset_month'),
                label: 'Mês atual',
                selected: query.kind == FinancialReportPeriodKind.currentMonth,
                onTap: () => _selectPreset(
                  ref,
                  start: monthStart,
                  end: monthEnd,
                ),
              ),
              _PresetChip(
                key: const Key('financial_report_preset_year'),
                label: 'Ano atual',
                selected: query.kind == FinancialReportPeriodKind.currentYear,
                onTap: () => _selectPreset(
                  ref,
                  start: DateTime(now.year, 1, 1),
                  end: DateTime(now.year, 12, 31),
                ),
              ),
              _PresetChip(
                key: const Key('financial_report_preset_custom'),
                label:
                    query.kind == FinancialReportPeriodKind.custom &&
                        query.customStart != null &&
                        query.customEnd != null
                    ? '${FinancialDisplayFormatter.civilDate(query.customStart!)}'
                          ' – ${FinancialDisplayFormatter.civilDate(query.customEnd!)}'
                    : 'Personalizado',
                selected: query.kind == FinancialReportPeriodKind.custom,
                onTap: () => _pickCustomPeriod(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          reportAsync.when(
            data: (report) =>
                _ReportBody(report: report, monthLabels: _monthLabels),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                key: Key('financial_report_loading'),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (_, _) => Text(
              'Não foi possível montar o relatório.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: FinancialPalette.expense,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report, required this.monthLabels});

  final FinancialPeriodReport report;
  final List<String> monthLabels;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          key: const Key('financial_report_period_label'),
          'Período: ${FinancialDisplayFormatter.civilDate(report.period.start)}'
          ' – ${FinancialDisplayFormatter.civilDate(report.period.end)}',
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.textTertiary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 10),
        _SummaryStrip(report: report),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 820;
            final categoryCard = _CategoryPanel(report: report);
            final evolutionCard = _MonthlyEvolution(
              report: report,
              monthLabels: monthLabels,
            );
            if (!sideBySide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  categoryCard,
                  const SizedBox(height: 18),
                  evolutionCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 52, child: categoryCard),
                const SizedBox(width: 18),
                Expanded(flex: 48, child: evolutionCard),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Compact numeric summary: the five period indicators condensed into a
/// single low-density strip so the charts keep visual protagonism.
class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.report});

  final FinancialPeriodReport report;

  @override
  Widget build(BuildContext context) {
    final balanceColor = report.balanceCents >= 0
        ? FinancialPalette.gold
        : FinancialPalette.expense;
    final items = [
      _SummaryItemData(
        key: const Key('financial_report_income'),
        label: 'Receitas',
        value: FinancialDisplayFormatter.money(report.totalIncomeCents),
        color: FinancialPalette.income,
      ),
      _SummaryItemData(
        key: const Key('financial_report_expense'),
        label: 'Despesas',
        value: FinancialDisplayFormatter.money(report.totalExpenseCents),
        color: FinancialPalette.expense,
      ),
      _SummaryItemData(
        key: const Key('financial_report_balance'),
        label: 'Saldo',
        value: FinancialDisplayFormatter.money(report.balanceCents),
        color: balanceColor,
      ),
      _SummaryItemData(
        key: const Key('financial_report_entry_count'),
        label: 'Lançamentos',
        value: '${report.entryCount}',
      ),
      _SummaryItemData(
        key: const Key('financial_report_pending_count'),
        label: 'Pendentes',
        value: '${report.pendingEntryCount}',
        color: FinancialPalette.pending,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 620;
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: FinancialPalette.cardRaised,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: FinancialPalette.border),
          ),
          child: wide
              ? Row(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const _VerticalDivider(),
                      Expanded(child: _SummaryItem(data: items[i])),
                    ],
                  ],
                )
              : Wrap(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      SizedBox(
                        width: (constraints.maxWidth) / 2,
                        child: _SummaryItem(data: items[i]),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _SummaryItemData {
  const _SummaryItemData({
    required this.key,
    required this.label,
    required this.value,
    this.color,
  });

  final Key key;
  final String label;
  final String value;
  final Color? color;
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.data});

  final _SummaryItemData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: data.key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.label,
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textTertiary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            data.value,
            style: AppTextStyles.titleMedium.copyWith(
              color: data.color ?? FinancialPalette.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CategoryPanel extends StatelessWidget {
  const _CategoryPanel({required this.report});

  final FinancialPeriodReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubTitle(
          'POR CATEGORIA',
          trailing: _categoryTrailing(report.categoryTotals),
        ),
        const SizedBox(height: 12),
        FinancialCategoryDonut(totals: report.categoryTotals),
      ],
    );
  }

  static Widget? _categoryTrailing(List<FinancialCategoryTotal> totals) {
    if (totals.isEmpty) {
      return null;
    }
    final entries = totals.fold<int>(0, (sum, total) => sum + total.entryCount);
    return Text(
      '$entries ${entries == 1 ? 'lançamento' : 'lançamentos'}',
      style: AppTextStyles.caption.copyWith(
        color: FinancialPalette.textTertiary,
        fontSize: 10.5,
      ),
    );
  }
}

class _MonthlyEvolution extends StatelessWidget {
  const _MonthlyEvolution({required this.report, required this.monthLabels});

  final FinancialPeriodReport report;
  final List<String> monthLabels;

  @override
  Widget build(BuildContext context) {
    final points = report.monthlyEvolution;
    // A period without a single movement has nothing to plot. Drawing the axis
    // anyway forced the painter to invent a 1-cent scale, which is exactly the
    // "R$ 0,01" nonsense the live inspection caught — an empty state is the
    // honest reading, matching the "Sem movimentações" donut beside it.
    final hasMovement = points.any(
      (point) => point.incomeCents != 0 || point.expenseCents != 0,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SubTitle('EVOLUÇÃO MENSAL'),
        const SizedBox(height: 12),
        if (points.isEmpty || !hasMovement)
          const _ChartEmptyState(
            icon: Icons.show_chart,
            message: 'Sem movimentações no período.',
          )
        else
          FinancialMonthlyEvolutionChart(
            key: const Key('financial_report_monthly_chart'),
            points: points,
            monthLabels: monthLabels,
          ),
      ],
    );
  }
}

/// Gold bar + uppercase letterspaced title, as in the reference panels.
class _PanelTitle extends StatelessWidget {
  const _PanelTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 13,
          decoration: BoxDecoration(
            color: FinancialPalette.gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.gold,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }
}

class _SubTitle extends StatelessWidget {
  const _SubTitle(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? FinancialPalette.gold.withValues(alpha: 0.14)
                : FinancialPalette.cardRaised,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? FinancialPalette.gold.withValues(alpha: 0.6)
                  : FinancialPalette.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: selected
                  ? FinancialPalette.gold
                  : FinancialPalette.textSecondary,
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// Elegant compact empty state used inside the chart areas so the dashboard
/// composition stays intact even with no data.
class _ChartEmptyState extends StatelessWidget {
  const _ChartEmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 30,
              color: FinancialPalette.gold.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: FinancialPalette.textTertiary,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  const _VerticalDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, color: FinancialPalette.divider);
  }
}
