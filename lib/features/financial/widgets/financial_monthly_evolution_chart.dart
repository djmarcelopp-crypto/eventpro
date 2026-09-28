import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/financial_monthly_evolution_point.dart';
import '../utils/financial_display_formatter.dart';

/// Line/area chart for the monthly financial evolution.
///
/// Pure presentation: it receives [FinancialMonthlyEvolutionPoint] values
/// already computed by the report calculator and only renders them. The
/// balance is highlighted with a gold line and a soft area fill; income and
/// expense appear as thinner secondary lines.
class FinancialMonthlyEvolutionChart extends StatelessWidget {
  const FinancialMonthlyEvolutionChart({
    super.key,
    required this.points,
    required this.monthLabels,
  });

  final List<FinancialMonthlyEvolutionPoint> points;

  /// Month labels used on the X axis, indexed by `month - 1`.
  final List<String> monthLabels;

  static const double _height = 300;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            _LegendItem(color: AppColors.primary, label: 'Saldo'),
            SizedBox(width: 16),
            _LegendItem(color: AppColors.success, label: 'Receitas'),
            SizedBox(width: 16),
            _LegendItem(color: AppColors.error, label: 'Despesas'),
          ],
        ),
        const SizedBox(height: 12),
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
          width: 10,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.secondaryText,
            fontSize: 11,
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

  static const _left = 10.0;
  static const _right = 10.0;
  static const _top = 16.0;
  static const _bottom = 26.0;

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

    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.6)
      ..strokeWidth = 1;

    // Horizontal grid lines at max, mid and zero.
    for (final value in <double>[maxValue, (maxValue + minValue) / 2, 0]) {
      final y = yFor(value);
      if (y < _top || y > size.height - _bottom) {
        continue;
      }
      canvas.drawLine(
        Offset(_left, y),
        Offset(_left + chartWidth, y),
        gridPaint,
      );
    }

    // Zero baseline slightly stronger.
    final zeroY = yFor(0);
    if (zeroY >= _top && zeroY <= size.height - _bottom) {
      canvas.drawLine(
        Offset(_left, zeroY),
        Offset(_left + chartWidth, zeroY),
        Paint()
          ..color = AppColors.border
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
    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.primary.withValues(alpha: 0.32),
          AppColors.primary.withValues(alpha: 0.03),
        ],
      ).createShader(areaRect);
    canvas.drawPath(areaPath, areaPaint);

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
            strokeWidth == 2.6 ? 3.6 : 2.4,
            Paint()..color = color,
          );
        }
      }
    }

    // Secondary lines first so the balance stays prominent.
    drawSeries(
      (point) => point.incomeCents.toDouble(),
      AppColors.success,
      strokeWidth: 1.8,
      drawPoints: true,
    );
    drawSeries(
      (point) => point.expenseCents.toDouble(),
      AppColors.error,
      strokeWidth: 1.8,
      drawPoints: true,
    );
    drawSeries(
      (point) => point.balanceCents.toDouble(),
      AppColors.primary,
      strokeWidth: 2.6,
      drawPoints: true,
    );

    // Month labels on the X axis.
    for (var i = 0; i < points.length; i++) {
      final label = monthLabels[points[i].month - 1];
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.secondaryText,
            fontSize: 10,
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
        Offset(cx - painter.width / 2, size.height - _bottom + 8),
      );
    }

    // Compact max value label on the top-right.
    final maxLabel = TextPainter(
      text: TextSpan(
        text: FinancialDisplayFormatter.money(maxValue.round()),
        style: AppTextStyles.caption.copyWith(
          color: AppColors.mutedWhite,
          fontSize: 10,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    maxLabel.paint(
      canvas,
      Offset(size.width - _right - maxLabel.width, _top - 14),
    );
  }

  @override
  bool shouldRepaint(covariant _EvolutionChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.monthLabels != monthLabels;
  }
}
