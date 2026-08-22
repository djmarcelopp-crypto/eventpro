import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_date_field.dart';
import '../../../core/widgets/app_section_header.dart';
import '../models/financial_category_total.dart';
import '../models/financial_flow_kind.dart';
import '../models/financial_period_report.dart';
import '../models/financial_report_period.dart';
import '../providers/financial_period_report_provider.dart';
import '../providers/financial_report_query_provider.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_monthly_evolution_chart.dart';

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
    final query = ref.read(financialReportQueryProvider);
    final now = DateTime.now();
    final start = await showAppDatePicker(
      context: context,
      initialDate: query.customStart ?? DateTime(now.year, now.month, 1),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Início do período',
    );
    if (start == null || !context.mounted) {
      return;
    }
    final end = await showAppDatePicker(
      context: context,
      initialDate: query.customEnd ?? start,
      firstDate: start,
      lastDate: DateTime(2100),
      helpText: 'Fim do período',
    );
    if (end == null) {
      return;
    }
    ref
        .read(financialReportQueryProvider.notifier)
        .setCustomPeriod(start: start, end: end);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(financialReportQueryProvider);
    final reportAsync = ref.watch(financialPeriodReportProvider);

    return AppCard(
      key: const Key('financial_report_panel'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Relatórios'),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const Key('financial_report_preset_month'),
                label: const Text('Mês atual'),
                selected: query.kind == FinancialReportPeriodKind.currentMonth,
                onSelected: (_) => ref
                    .read(financialReportQueryProvider.notifier)
                    .selectPreset(FinancialReportPeriodKind.currentMonth),
              ),
              ChoiceChip(
                key: const Key('financial_report_preset_year'),
                label: const Text('Ano atual'),
                selected: query.kind == FinancialReportPeriodKind.currentYear,
                onSelected: (_) => ref
                    .read(financialReportQueryProvider.notifier)
                    .selectPreset(FinancialReportPeriodKind.currentYear),
              ),
              ChoiceChip(
                key: const Key('financial_report_preset_custom'),
                label: Text(
                  query.kind == FinancialReportPeriodKind.custom &&
                          query.customStart != null &&
                          query.customEnd != null
                      ? '${FinancialDisplayFormatter.civilDate(query.customStart!)}'
                            ' – ${FinancialDisplayFormatter.civilDate(query.customEnd!)}'
                      : 'Personalizado',
                ),
                selected: query.kind == FinancialReportPeriodKind.custom,
                onSelected: (_) => _pickCustomPeriod(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 18),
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
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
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
            color: AppColors.mutedWhite,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        _SummaryStrip(report: report),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 780;
            final categoryCard = _CategorySummary(report: report);
            final evolutionCard = _MonthlyEvolution(
              report: report,
              monthLabels: monthLabels,
            );
            if (!sideBySide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  categoryCard,
                  const SizedBox(height: 16),
                  evolutionCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: categoryCard),
                const SizedBox(width: 16),
                Expanded(child: evolutionCard),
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
        ? AppColors.success
        : AppColors.error;
    final items = [
      _SummaryItemData(
        key: const Key('financial_report_income'),
        label: 'Receitas',
        value: FinancialDisplayFormatter.money(report.totalIncomeCents),
        color: AppColors.success,
      ),
      _SummaryItemData(
        key: const Key('financial_report_expense'),
        label: 'Despesas',
        value: FinancialDisplayFormatter.money(report.totalExpenseCents),
        color: AppColors.error,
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
        color: AppColors.warning,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 620;
        final card = AppCard(
          padding: const EdgeInsets.symmetric(vertical: 10),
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
                        width: (constraints.maxWidth - 8) / 2,
                        child: _SummaryItem(data: items[i]),
                      ),
                  ],
                ),
        );
        return card;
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            data.value,
            style: AppTextStyles.titleMedium.copyWith(
              color: data.color ?? AppColors.white,
              fontSize: 14,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CategorySummary extends StatelessWidget {
  const _CategorySummary({required this.report});

  final FinancialPeriodReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(title: 'Por categoria'),
        const SizedBox(height: 12),
        if (report.categoryTotals.isEmpty)
          const _ChartEmptyState(
            icon: Icons.category_outlined,
            message: 'Nenhuma categoria no período.',
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < report.categoryTotals.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  _CategoryBarRow(
                    key: Key(
                      'financial_report_category_'
                      '${report.categoryTotals[i].categoryId}',
                    ),
                    total: report.categoryTotals[i],
                    maxCents: report.categoryTotals
                        .map((total) => total.totalCents)
                        .fold(0, (a, b) => a > b ? a : b),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  const _CategoryBarRow({
    super.key,
    required this.total,
    required this.maxCents,
  });

  final FinancialCategoryTotal total;
  final int maxCents;

  @override
  Widget build(BuildContext context) {
    final ratio = maxCents <= 0 ? 0.0 : total.totalCents / maxCents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                color: total.kind.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                total.categoryName,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${total.entryCount} · '
              '${FinancialDisplayFormatter.money(total.totalCents)}',
              style: AppTextStyles.bodyMedium.copyWith(
                color: total.kind.color,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.02, 1.0),
            minHeight: 7,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(total.kind.color),
          ),
        ),
      ],
    );
  }
}

class _MonthlyEvolution extends StatelessWidget {
  const _MonthlyEvolution({required this.report, required this.monthLabels});

  final FinancialPeriodReport report;
  final List<String> monthLabels;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(title: 'Evolução mensal'),
        const SizedBox(height: 12),
        if (report.monthlyEvolution.isEmpty)
          const _ChartEmptyState(
            icon: Icons.show_chart,
            message: 'Sem meses no período.',
          )
        else
          AppCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
            child: FinancialMonthlyEvolutionChart(
              key: const Key('financial_report_monthly_chart'),
              points: report.monthlyEvolution,
              monthLabels: monthLabels,
            ),
          ),
      ],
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
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 30, color: AppColors.border),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.mutedWhite,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  const _VerticalDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: AppColors.border);
  }
}
