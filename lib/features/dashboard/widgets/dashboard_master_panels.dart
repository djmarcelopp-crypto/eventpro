import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// PAINÉIS DA VISÃO GERAL — composição da referência oficial
/// (`Dashboard premium de eventos em ouro e carvão`, 1585×992).
///
/// A referência desenha três blocos abaixo da saudação e dos indicadores:
///
///   1. FATURAMENTO MENSAL — 12 barras douradas com eixo de valores à
///      esquerda e rótulos de mês embaixo;
///   2. STATUS DOS EVENTOS — rosca com legenda de três estados;
///   3. PRÓXIMOS EVENTOS — tabela de cinco colunas com atalho "Ver todos".
///
/// Tudo aqui é apresentação: os números chegam prontos da tela. Nenhuma
/// métrica é inventada — quando a lista está vazia o painel desenha o mesmo
/// esqueleto com zeros, como a referência faria com um negócio recém-criado.

/// Superfície padrão dos painéis: grafite quente, fio dourado e raio 18.
class DashboardPanelSurface extends StatelessWidget {
  const DashboardPanelSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.14),
        ),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B1813), Color(0xFF141414)],
        ),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Cabeçalho interno dos painéis (título à esquerda, acessório à direita).
class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.title, this.trailing, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.94),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 10.5,
                    color: Colors.white.withValues(alpha: 0.54),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

// ===========================================================================
// 1. FATURAMENTO MENSAL
// ===========================================================================

class DashboardRevenuePanel extends StatelessWidget {
  const DashboardRevenuePanel({
    super.key,
    required this.monthlyCents,
    required this.year,
  });

  /// Total por mês (1..12). Meses ausentes valem zero.
  final Map<int, int> monthlyCents;
  final int year;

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

  @override
  Widget build(BuildContext context) {
    final values = List<int>.generate(
      12,
      (index) => monthlyCents[index + 1] ?? 0,
    );
    final maxCents = values.fold<int>(0, math.max);

    return DashboardPanelSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(
            title: 'Faturamento Mensal',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                '$year',
                style: AppTextStyles.caption.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: CustomPaint(
              painter: _RevenueBarsPainter(
                values: values,
                maxCents: maxCents,
                monthLabels: _monthLabels,
                highlightMonth: DateTime.now().month,
                isCurrentYear: DateTime.now().year == year,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _RevenueBarsPainter extends CustomPainter {
  const _RevenueBarsPainter({
    required this.values,
    required this.maxCents,
    required this.monthLabels,
    required this.highlightMonth,
    required this.isCurrentYear,
  });

  final List<int> values;
  final int maxCents;
  final List<String> monthLabels;
  final int highlightMonth;
  final bool isCurrentYear;

  static const _gutter = 46.0;
  static const _axis = 22.0;
  static const _grid = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final plot = Rect.fromLTRB(
      _gutter,
      6,
      size.width,
      math.max(size.height - _axis, 8),
    );
    if (plot.width <= 0 || plot.height <= 0) return;

    // Topo do eixo: arredonda para um múltiplo "redondo" acima do maior mês.
    final ceiling = _niceCeiling(maxCents);

    final gridPaint = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.075);
    final labelStyle = AppTextStyles.caption.copyWith(
      fontSize: 9,
      color: Colors.white.withValues(alpha: 0.5),
    );

    for (var i = 0; i <= _grid; i++) {
      final t = i / _grid;
      final y = plot.bottom - plot.height * t;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final text = _compactCurrency((ceiling * t).round());
      _paintText(
        canvas,
        text,
        labelStyle,
        Offset(0, y - 6),
        maxWidth: _gutter - 8,
        align: TextAlign.right,
      );
    }

    final slot = plot.width / values.length;
    final barWidth = math.min(slot * 0.46, 26.0);
    final radius = Radius.circular(math.min(barWidth / 2, 4));

    for (var i = 0; i < values.length; i++) {
      final t = ceiling <= 0 ? 0.0 : values[i] / ceiling;
      final height = math.max(t * plot.height, values[i] > 0 ? 3.0 : 1.5);
      final centerX = plot.left + slot * (i + 0.5);
      final rect = Rect.fromLTWH(
        centerX - barWidth / 2,
        plot.bottom - height,
        barWidth,
        height,
      );
      final active = isCurrentYear && highlightMonth == i + 1;
      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: active
              ? [const Color(0xFF8A6A12), const Color(0xFFE0BC55)]
              : [const Color(0xFF6E5510), const Color(0xFFC9A227)],
        ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: radius,
          topRight: radius,
        ),
        barPaint,
      );

      _paintText(
        canvas,
        monthLabels[i],
        AppTextStyles.caption.copyWith(
          fontSize: 9,
          color: Colors.white.withValues(alpha: active ? 0.86 : 0.5),
        ),
        Offset(centerX - slot / 2, plot.bottom + 7),
        maxWidth: slot,
        align: TextAlign.center,
      );
    }
  }

  int _niceCeiling(int value) {
    if (value <= 0) return 100000;
    final magnitude = math
        .pow(10, (math.log(value) / math.ln10).floor())
        .toDouble();
    for (final step in [1, 2, 2.5, 5, 10]) {
      final candidate = magnitude * step;
      if (candidate >= value) return candidate.round();
    }
    return (magnitude * 10).round();
  }

  String _compactCurrency(int cents) {
    final reais = cents / 100;
    if (reais >= 1000000) {
      return 'R\$ ${(reais / 1000000).toStringAsFixed(1)}M';
    }
    if (reais >= 1000) {
      return 'R\$ ${(reais / 1000).round()}k';
    }
    return 'R\$ ${reais.round()}';
  }

  void _paintText(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset offset, {
    required double maxWidth,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _RevenueBarsPainter oldDelegate) =>
      oldDelegate.maxCents != maxCents ||
      oldDelegate.isCurrentYear != isCurrentYear ||
      oldDelegate.values.any((value) => !oldDelegate.values.contains(value)) ||
      oldDelegate.values.length != values.length ||
      !_sameValues(oldDelegate.values, values);

  bool _sameValues(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

// ===========================================================================
// 2. STATUS DOS EVENTOS
// ===========================================================================

class DashboardStatusSlice {
  const DashboardStatusSlice({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;
}

class DashboardEventStatusPanel extends StatelessWidget {
  const DashboardEventStatusPanel({super.key, required this.slices});

  final List<DashboardStatusSlice> slices;

  static const _fallback = [
    DashboardStatusSlice(
      label: 'Confirmados',
      value: 0,
      color: Color(0xFFC9A227),
    ),
    DashboardStatusSlice(
      label: 'Pendentes',
      value: 0,
      color: Color(0xFF6E6A63),
    ),
    DashboardStatusSlice(
      label: 'Cancelados',
      value: 0,
      color: Color(0xFF8C3A31),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final effective = slices.isEmpty ? _fallback : slices;
    final total = effective.fold<int>(0, (sum, slice) => sum + slice.value);

    return DashboardPanelSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PanelHeader(
            title: 'Status dos eventos',
            subtitle: 'Distribuição dos eventos',
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: CustomPaint(
                    painter: _DonutPainter(slices: effective, total: total),
                    child: const SizedBox.expand(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final slice in effective)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: slice.color,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  slice.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.caption.copyWith(
                                    fontSize: 10.5,
                                    color: Colors.white.withValues(alpha: 0.76),
                                  ),
                                ),
                              ),
                              Text(
                                _percentLabel(slice.value, total),
                                style: AppTextStyles.caption.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _percentLabel(int value, int total) {
    if (total <= 0) return '0%';
    return '${(value / total * 100).round()}%';
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.slices, required this.total});

  final List<DashboardStatusSlice> slices;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = side * 0.14;
    final rect = Rect.fromCircle(
      center: center,
      radius: (side - stroke) / 2,
    );

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withValues(alpha: 0.05);
    canvas.drawCircle(center, (side - stroke) / 2, track);

    if (total <= 0) return;

    var start = -math.pi / 2;
    const gap = 0.035;
    for (final slice in slices) {
      if (slice.value <= 0) continue;
      final sweep = (slice.value / total) * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = slice.color;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.01),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.slices.length != slices.length ||
      !_sameSlices(oldDelegate.slices, slices);

  bool _sameSlices(List<DashboardStatusSlice> a, List<DashboardStatusSlice> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].value != b[i].value || a[i].color != b[i].color) return false;
    }
    return true;
  }
}

// ===========================================================================
// 3. PRÓXIMOS EVENTOS
// ===========================================================================

class DashboardUpcomingRow {
  const DashboardUpcomingRow({
    required this.title,
    required this.client,
    required this.date,
    required this.statusLabel,
    required this.statusColor,
    required this.value,
  });

  final String title;
  final String client;
  final String date;
  final String statusLabel;
  final Color statusColor;
  final String value;
}

class DashboardUpcomingEventsTable extends StatelessWidget {
  const DashboardUpcomingEventsTable({
    super.key,
    required this.rows,
    required this.onSeeAll,
  });

  final List<DashboardUpcomingRow> rows;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return DashboardPanelSurface(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(title: 'Próximos eventos', trailing: _seeAll()),
          const SizedBox(height: 10),
          const _HeaderRow(),
          const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Text(
                'Nenhum evento agendado.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.34),
                ),
              ),
            )
          else
            for (final row in rows) _DataRow(row: row),
        ],
      ),
    );
  }

  Widget _seeAll() {
    return TextButton(
      onPressed: onSeeAll,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        'Ver todos',
        style: AppTextStyles.caption.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppColors.primary.withValues(alpha: 0.92),
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  static const _flex = [30, 26, 16, 14, 14];

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.caption.copyWith(
      fontSize: 9,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.1,
      color: Colors.white.withValues(alpha: 0.46),
    );
    const labels = ['EVENTO', 'CLIENTE', 'DATA', 'STATUS', 'VALOR'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              flex: _flex[i],
              child: Text(
                labels[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: i >= 3 ? TextAlign.right : TextAlign.left,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({required this.row});

  final DashboardUpcomingRow row;

  static const _flex = [30, 26, 16, 14, 14];

  @override
  Widget build(BuildContext context) {
    final primary = AppTextStyles.caption.copyWith(
      fontSize: 11.5,
      color: Colors.white.withValues(alpha: 0.88),
    );
    final muted = AppTextStyles.caption.copyWith(
      fontSize: 11,
      color: Colors.white.withValues(alpha: 0.62),
    );
    return Container(
      height: 38,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0x0FFFFFFF)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: _flex[0],
            child: Text(
              row.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: primary,
            ),
          ),
          Expanded(
            flex: _flex[1],
            child: Text(
              row.client,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
          Expanded(
            flex: _flex[2],
            child: Text(row.date, maxLines: 1, style: muted),
          ),
          Expanded(
            flex: _flex[3],
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: row.statusColor.withValues(alpha: 0.14),
                  border: Border.all(
                    color: row.statusColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  row.statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: row.statusColor,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: _flex[4],
            child: Text(
              row.value,
              maxLines: 1,
              textAlign: TextAlign.right,
              style: primary.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
