import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_monthly_evolution_point.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_palette.dart';

/// Line/area chart for the monthly financial evolution.
///
/// Pure presentation: it receives [FinancialMonthlyEvolutionPoint] values
/// already computed by the report calculator and only renders them. The
/// balance is highlighted with a gold line and a soft area fill; income and
/// expense appear as thinner secondary lines, with a value axis on the left —
/// the composition of the approved reference.
class FinancialMonthlyEvolutionChart extends StatelessWidget {
  const FinancialMonthlyEvolutionChart({
    super.key,
    required this.points,
    required this.monthLabels,
  });

  final List<FinancialMonthlyEvolutionPoint> points;

  /// Month labels used on the X axis, indexed by `month - 1`.
  final List<String> monthLabels;

  static const double _height = 196;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            _LegendItem(color: FinancialPalette.gold, label: 'Saldo'),
            SizedBox(width: 16),
            _LegendItem(color: FinancialPalette.income, label: 'Receitas'),
            SizedBox(width: 16),
            _LegendItem(color: FinancialPalette.expense, label: 'Despesas'),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: _height,
          width: double.infinity,
          child: CustomPaint(
            painter: _EvolutionChartPainter(
              points: points,
              monthLabels: monthLabels,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.textSecondary,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }
}

class _EvolutionChartPainter extends CustomPainter {
  _EvolutionChartPainter({required this.points, required this.monthLabels});

  final List<FinancialMonthlyEvolutionPoint> points;
  final List<String> monthLabels;

  /// Room for the "R$ 0,00" style axis labels.
  static const _left = 46.0;
  static const _right = 10.0;
  static const _top = 14.0;
  static const _bottom = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }

    final chartWidth = size.width - _left - _right;
    final chartHeight = size.height - _top - _bottom;
    if (chartWidth <= 0 || chartHeight <= 0) {
      return;
    }

    var minValue = 0.0;
    var maxValue = 0.0;
    for (final point in points) {
      maxValue = math.max(
        maxValue,
        math.max(
          point.incomeCents.toDouble(),
          math.max(
            point.expenseCents.toDouble(),
            point.balanceCents.toDouble(),
          ),
        ),
      );
      minValue = math.min(
        minValue,
        math.min(
          point.incomeCents.toDouble(),
          math.min(
            point.expenseCents.toDouble(),
            point.balanceCents.toDouble(),
          ),
        ),
      );
    }
    if (maxValue <= 0) {
      maxValue = 1;
    }
    final range = maxValue - minValue;
    if (range <= 0) {
      return;
    }

    double xFor(int index) {
      if (points.length == 1) {
        return _left + chartWidth / 2;
      }
      return _left + index / (points.length - 1) * chartWidth;
    }

    double yFor(double value) {
      return _top + (maxValue - value) / range * chartHeight;
    }

    // Five horizontal grid lines with compact axis labels, as in the
    // reference (0%, 25%, 50%, 75%, 100% of the range).
    const divisions = 4;
    final gridPaint = Paint()
      ..color = FinancialPalette.divider
      ..strokeWidth = 1;

    for (var step = 0; step <= divisions; step++) {
      final value = minValue + range * step / divisions;
      final y = yFor(value);
      if (y < _top - 1 || y > size.height - _bottom + 1) {
        continue;
      }
      canvas.drawLine(
        Offset(_left, y),
        Offset(_left + chartWidth, y),
        gridPaint,
      );

      final label = TextPainter(
        text: TextSpan(
          text: _compactMoney(value.round()),
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.textTertiary,
            fontSize: 9,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: _left - 8);
      label.paint(
        canvas,
        Offset(_left - 8 - label.width, y - label.height / 2),
      );
    }

    // Zero baseline slightly stronger.
    final zeroY = yFor(0);
    if (zeroY >= _top && zeroY <= size.height - _bottom) {
      canvas.drawLine(
        Offset(_left, zeroY),
        Offset(_left + chartWidth, zeroY),
        Paint()
          ..color = FinancialPalette.border
          ..strokeWidth = 1.2,
      );
    }

    // Area fill under the balance line, from the line down to the zero line.
    final areaPath = Path()
      ..moveTo(xFor(0), yFor(points[0].balanceCents.toDouble()));
    for (var i = 1; i < points.length; i++) {
      areaPath.lineTo(xFor(i), yFor(points[i].balanceCents.toDouble()));
    }
    areaPath.lineTo(xFor(points.length - 1), zeroY);
    areaPath.lineTo(xFor(0), zeroY);
    areaPath.close();
    final areaRect = Rect.fromLTRB(
      _left,
      math.min(yFor(points.first.balanceCents.toDouble()), zeroY),
      _left + chartWidth,
      math.max(yFor(points.first.balanceCents.toDouble()), zeroY),
    );
    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            FinancialPalette.gold.withValues(alpha: 0.30),
            FinancialPalette.gold.withValues(alpha: 0.02),
          ],
        ).createShader(areaRect),
    );

    void drawSeries(
      double Function(FinancialMonthlyEvolutionPoint) selector,
      Color color, {
      required double strokeWidth,
      required bool drawPoints,
    }) {
      final path = Path()..moveTo(xFor(0), yFor(selector(points[0])));
      for (var i = 1; i < points.length; i++) {
        path.lineTo(xFor(i), yFor(selector(points[i])));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      if (drawPoints) {
        for (var i = 0; i < points.length; i++) {
          canvas.drawCircle(
            Offset(xFor(i), yFor(selector(points[i]))),
            strokeWidth == 2.6 ? 3.2 : 2.1,
            Paint()..color = color,
          );
        }
      }
    }

    // Secondary lines first so the balance stays prominent.
    drawSeries(
      (point) => point.incomeCents.toDouble(),
      FinancialPalette.income,
      strokeWidth: 1.6,
      drawPoints: true,
    );
    drawSeries(
      (point) => point.expenseCents.toDouble(),
      FinancialPalette.expense,
      strokeWidth: 1.6,
      drawPoints: true,
    );
    drawSeries(
      (point) => point.balanceCents.toDouble(),
      FinancialPalette.gold,
      strokeWidth: 2.4,
      drawPoints: true,
    );

    // Month labels on the X axis. Em telas estreitas (iPhone) doze meses não
    // cabem lado a lado: em vez de sobrepor o texto, rotula a cada N meses,
    // mantendo sempre o primeiro e o último pontos legíveis.
    final step = points.length > 1 ? xFor(1) - xFor(0) : chartWidth;
    var skip = 1;
    if (step > 0) {
      final probe = TextPainter(
        text: TextSpan(
          text: 'DEZ',
          style: AppTextStyles.caption.copyWith(fontSize: 9.5),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final needed = probe.width + 12;
      skip = math.max(1, (needed / step).ceil());
    }
    for (var i = 0; i < points.length; i++) {
      final isLast = i == points.length - 1;
      if (i % skip != 0 && !isLast) {
        continue;
      }
      final label = monthLabels[points[i].month - 1];
      if (label.isEmpty) {
        continue;
      }
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.textSecondary,
            fontSize: 9.5,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final cx = xFor(i).clamp(
        _left + painter.width / 2,
        size.width - _right - painter.width / 2,
      );
      painter.paint(
        canvas,
        Offset(cx - painter.width / 2, size.height - _bottom + 7),
      );
    }
  }

  /// Axis labels must stay narrow: "R$ 18,0 mil" instead of a full amount.
  ///
  /// The sign goes before the currency symbol ("-R$ 4,5 mil"), matching how the
  /// balance is rendered everywhere else in the module.
  static String _compactMoney(int cents) {
    final absCents = cents.abs();
    if (absCents < 100000) {
      return FinancialDisplayFormatter.money(cents);
    }
    final thousands = absCents / 100000;
    final text = thousands.toStringAsFixed(1).replaceAll('.', ',');
    return '${cents < 0 ? '-' : ''}R\$ $text mil';
  }

  @override
  bool shouldRepaint(covariant _EvolutionChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.monthLabels != monthLabels;
  }
}
