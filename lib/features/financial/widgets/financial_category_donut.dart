import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_category_total.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_palette.dart';

/// Donut chart plus legend for the "Por categoria" panel.
///
/// Presentation only: slices come straight from
/// `FinancialPeriodReport.categoryTotals`, already ordered by amount. When
/// there are more than [_maxSlices] categories the remainder is grouped into a
/// single "Outros" slice so the legend stays readable — the grouped amount is
/// the exact sum of the remaining real totals.
class FinancialCategoryDonut extends StatelessWidget {
  const FinancialCategoryDonut({super.key, required this.totals});

  final List<FinancialCategoryTotal> totals;

  static const int _maxSlices = 5;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) {
      return const _DonutEmptyState();
    }

    final slices = _slicesFor(totals);
    final totalCents = slices.fold<int>(0, (sum, slice) => sum + slice.cents);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 460;
        final chart = SizedBox(
          width: 150,
          height: 150,
          child: CustomPaint(
            painter: _DonutPainter(
              slices: slices,
              totalCents: totalCents,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TOTAL',
                    style: AppTextStyles.caption.copyWith(
                      color: FinancialPalette.textTertiary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    FinancialDisplayFormatter.money(totalCents),
                    style: AppTextStyles.titleMedium.copyWith(
                      color: FinancialPalette.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final legend = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < slices.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _LegendRow(slice: slices[i], totalCents: totalCents),
            ],
          ],
        );

        if (!wide) {
          return Column(
            children: [
              chart,
              const SizedBox(height: 14),
              legend,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            chart,
            const SizedBox(width: 24),
            Expanded(child: legend),
          ],
        );
      },
    );
  }

  static List<_DonutSlice> _slicesFor(List<FinancialCategoryTotal> totals) {
    final slices = <_DonutSlice>[];
    final visible = totals.length > _maxSlices
        ? totals.take(_maxSlices - 1).toList(growable: false)
        : totals;

    for (var i = 0; i < visible.length; i++) {
      slices.add(
        _DonutSlice(
          label: visible[i].categoryName,
          cents: visible[i].totalCents,
          color: FinancialPalette.categorySeries[
              i % FinancialPalette.categorySeries.length],
        ),
      );
    }

    if (totals.length > _maxSlices) {
      final rest = totals.skip(_maxSlices - 1);
      slices.add(
        _DonutSlice(
          label: 'Outros',
          cents: rest.fold<int>(0, (sum, total) => sum + total.totalCents),
          color: FinancialPalette.categorySeries.last,
        ),
      );
    }
    return slices;
  }
}

class _DonutSlice {
  const _DonutSlice({
    required this.label,
    required this.cents,
    required this.color,
  });

  final String label;
  final int cents;
  final Color color;
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.slice, required this.totalCents});

  final _DonutSlice slice;
  final int totalCents;

  @override
  Widget build(BuildContext context) {
    final percent = totalCents <= 0 ? 0.0 : slice.cents / totalCents * 100;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            slice.label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 12.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${percent.toStringAsFixed(0)}%',
          style: AppTextStyles.bodyMedium.copyWith(
            color: FinancialPalette.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 88,
          child: Text(
            FinancialDisplayFormatter.money(slice.cents),
            textAlign: TextAlign.right,
            style: AppTextStyles.bodyMedium.copyWith(
              color: slice.color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _DonutEmptyState extends StatelessWidget {
  const _DonutEmptyState();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.donut_large_outlined,
              size: 30,
              color: FinancialPalette.gold.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 10),
            Text(
              'Sem movimentações no período',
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

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices, required this.totalCents});

  final List<_DonutSlice> slices;
  final int totalCents;

  static const double _strokeWidth = 22;

  @override
  void paint(Canvas canvas, Size size) {
    if (totalCents <= 0) {
      return;
    }
    final rect = Rect.fromLTWH(
      _strokeWidth / 2,
      _strokeWidth / 2,
      size.width - _strokeWidth,
      size.height - _strokeWidth,
    );

    final background = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..color = FinancialPalette.cardRaised;
    canvas.drawArc(rect, 0, math.pi * 2, false, background);

    const gap = 0.035;
    var startAngle = -math.pi / 2;

    for (final slice in slices) {
      final sweep = slice.cents / totalCents * math.pi * 2;
      if (sweep <= 0) {
        continue;
      }
      final usable = math.max(sweep - gap, 0.0);
      canvas.drawArc(
        rect,
        startAngle,
        usable,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _strokeWidth
          ..strokeCap = StrokeCap.butt
          ..color = slice.color,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    if (oldDelegate.totalCents != totalCents ||
        oldDelegate.slices.length != slices.length) {
      return true;
    }
    for (var i = 0; i < slices.length; i++) {
      if (oldDelegate.slices[i].cents != slices[i].cents ||
          oldDelegate.slices[i].color != slices[i].color) {
        return true;
      }
    }
    return false;
  }
}
