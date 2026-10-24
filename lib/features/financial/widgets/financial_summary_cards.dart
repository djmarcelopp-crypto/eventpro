import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_global_summary.dart';
import '../models/financial_indicator_delta.dart';
import '../models/financial_period_comparison.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_palette.dart';

/// Indicator the user tapped on the summary strip.
enum FinancialSummaryIndicator { income, expense, balance, pending }

/// Four indicator cards in a single row, following the approved reference:
/// uppercase label, large coloured value and a comparison line against the
/// equivalent previous period.
///
/// Every card is actionable so the chevron in the reference has a real
/// meaning: income/expense/pending apply the matching list filter, and the
/// balance reveals both sides that compose it.
class FinancialSummaryCards extends StatelessWidget {
  const FinancialSummaryCards({
    super.key,
    required this.summary,
    this.comparison,
    this.onIndicatorTap,
  });

  final FinancialGlobalSummary summary;

  /// Comparison against the previous window. `null` when no period is
  /// selected or the previous window has no base to compare against.
  final FinancialPeriodComparison? comparison;

  final ValueChanged<FinancialSummaryIndicator>? onIndicatorTap;

  @override
  Widget build(BuildContext context) {
    final balanceIsPositive = summary.balanceCents >= 0;

    final cards = <Widget>[
      _IndicatorCard(
        key: const Key('financial_summary_income'),
        label: 'Receitas',
        value: FinancialDisplayFormatter.money(summary.totalIncomeCents),
        color: FinancialPalette.income,
        delta: comparison?.income,
        onTap: onIndicatorTap == null
            ? null
            : () => onIndicatorTap!(FinancialSummaryIndicator.income),
      ),
      _IndicatorCard(
        key: const Key('financial_summary_expense'),
        label: 'Despesas',
        value: FinancialDisplayFormatter.money(summary.totalExpenseCents),
        color: FinancialPalette.expense,
        delta: comparison?.expense,
        onTap: onIndicatorTap == null
            ? null
            : () => onIndicatorTap!(FinancialSummaryIndicator.expense),
      ),
      _IndicatorCard(
        key: const Key('financial_summary_balance'),
        label: 'Saldo',
        value: FinancialDisplayFormatter.money(summary.balanceCents),
        color: balanceIsPositive ? FinancialPalette.gold : FinancialPalette.expense,
        delta: comparison?.balance,
        onTap: onIndicatorTap == null
            ? null
            : () => onIndicatorTap!(FinancialSummaryIndicator.balance),
      ),
      _IndicatorCard(
        key: const Key('financial_summary_pending'),
        label: 'Pendentes',
        value: FinancialDisplayFormatter.money(summary.pendingCents),
        color: FinancialPalette.pending,
        delta: comparison?.pending,
        onTap: onIndicatorTap == null
            ? null
            : () => onIndicatorTap!(FinancialSummaryIndicator.pending),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const gap = 16.0;

        if (width >= 820) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        if (width >= 460) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: gap),
                  Expanded(child: cards[1]),
                ],
              ),
              const SizedBox(height: gap),
              Row(
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: gap),
                  Expanded(child: cards[3]),
                ],
              ),
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              cards[i],
            ],
          ],
        );
      },
    );
  }
}

class _IndicatorCard extends StatelessWidget {
  const _IndicatorCard({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.delta,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final FinancialIndicatorDelta? delta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: FinancialPalette.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: FinancialPalette.border),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label.toUpperCase(),
                        style: AppTextStyles.caption.copyWith(
                          color: FinancialPalette.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: FinancialPalette.gold.withValues(alpha: 0.75),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  value,
                  style: AppTextStyles.headlineMedium.copyWith(
                    color: color,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                _DeltaLine(delta: delta),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "↑ +12,5% vs. período anterior" — or a neutral dash when there is no base.
class _DeltaLine extends StatelessWidget {
  const _DeltaLine({required this.delta});

  final FinancialIndicatorDelta? delta;

  @override
  Widget build(BuildContext context) {
    final percent = delta?.percentChange;
    final hasBase = percent != null;
    final isUp = (delta?.isUp ?? false) && hasBase;
    final color = !hasBase
        ? FinancialPalette.textTertiary
        : delta!.isFlat
        ? FinancialPalette.textSecondary
        : isUp
        ? FinancialPalette.income
        : FinancialPalette.expense;

    final arrow = !hasBase || delta!.isFlat
        ? null
        : isUp
        ? Icons.arrow_upward_rounded
        : Icons.arrow_downward_rounded;

    final text = percent == null
        ? '—'
        : '${percent >= 0 ? '+' : ''}'
              '${percent.toStringAsFixed(1).replaceAll('.', ',')}%';

    return Row(
      children: [
        if (arrow != null) ...[
          Icon(arrow, size: 13, color: color),
          const SizedBox(width: 2),
        ],
        Text(
          text,
          style: AppTextStyles.caption.copyWith(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'vs. período anterior',
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textTertiary,
              fontSize: 10.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
