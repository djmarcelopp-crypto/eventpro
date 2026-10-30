import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../agenda/models/agenda_occupancy.dart';

/// PRÓXIMOS COMPROMISSOS — último bloco da Home de referência
/// (`Dashboard OPPER PRO em modo escuro`).
///
/// Medido na prancha (897 px → 430 lógicos, fator 2,086):
/// * container de largura total, **398 × 136,7**, raio 20 e filete neutro;
/// * cabeçalho de **33** com ícone de calendário (20), título em caixa alta
///   10,5 com entreletra 1,9 e "Ver agenda" 11,5;
/// * cada linha tem **50** de altura: caixa de data 44 × 36 (dia 16, mês 8,5),
///   fio dourado vertical, título 12,5 e horário/local 11;
/// * seta de acesso 18 à direita.
///
/// O bloco é deliberadamente compacto: na referência ele fecha a tela sem
/// competir com a grade de módulos. Dados REAIS do snapshot — nada é fabricado.
class DashboardUpcomingEvents extends StatelessWidget {
  const DashboardUpcomingEvents({
    super.key,
    required this.events,
    required this.onOpenAgenda,
  });

  final List<AgendaOccupancy> events;
  final VoidCallback onOpenAgenda;

  /// A prancha desenha duas linhas. A lista completa é a Agenda, para onde o
  /// "Ver agenda" leva.
  static const int maxRows = 2;

  static const double _radius = 20;

  static const List<String> _months = [
    'JAN',
    'FEV',
    'MAR',
    'ABR',
    'MAI',
    'JUN',
    'JUL',
    'AGO',
    'SET',
    'OUT',
    'NOV',
    'DEZ',
  ];

  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final shown = events.take(maxRows).toList(growable: false);

    return DecoratedBox(
      key: const Key('dashboard_mobile_upcoming'),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0A),
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: CustomPaint(
        painter: const _BlockEdgePainter(_radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // CABEÇALHO — 30 de altura.
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 5, 8, 5),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: Color(0xFFF1BF61),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'PRÓXIMOS COMPROMISSOS',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.9,
                          height: 1.2,
                          color: const Color(0xFFF2F2F2).withValues(
                            alpha: 0.96,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onOpenAgenda,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Ver agenda',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.goldMuted,
                            ),
                          ),
                          SizedBox(width: 1),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 15,
                            color: AppColors.goldMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              color: Colors.white.withValues(alpha: 0.07),
            ),
            if (shown.isEmpty)
              const _UpcomingEmpty()
            else
              for (var index = 0; index < shown.length; index++) ...[
                if (index > 0)
                  Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                _UpcomingRow(event: shown[index], onTap: onOpenAgenda),
              ],
          ],
        ),
      ),
    );
  }
}

class _UpcomingEmpty extends StatelessWidget {
  const _UpcomingEmpty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      key: Key('dashboard_mobile_upcoming_empty'),
      padding: EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Row(
        children: [
          Icon(Icons.event_available_rounded, size: 16, color: Color(0xFFF1BF61)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nenhum compromisso hoje',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                height: 1.25,
                color: Color(0xFF9C9C9C),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uma linha de compromisso: data | fio | nome + horário/local | seta.
class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.event, required this.onTap});

  final AgendaOccupancy event;
  final VoidCallback onTap;

  /// Altura da linha. A prancha desenha 50; o bloco pedido é mais compacto
  /// verticalmente, então a linha fecha em 45 sem perder data, evento,
  /// horário/local nem a seta.
  static const double _rowHeight = 45;

  /// Data em caixa de 42 × 34.
  Widget _dateBox() {
    final month = DashboardUpcomingEvents._months[event.start.month - 1];
    return Container(
      width: 42,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${event.start.day}',
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.0,
              letterSpacing: -0.4,
              color: Color(0xFFF2F2F2),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            month,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 8,
              fontWeight: FontWeight.w600,
              height: 1.0,
              letterSpacing: 1.2,
              color: Color(0xFF9C9C9C),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final venue = event.venue?.trim();
    final place = (venue != null && venue.isNotEmpty) ? venue : null;
    final when = place == null
        ? DashboardUpcomingEvents.time(event.start)
        : '${DashboardUpcomingEvents.time(event.start)}  ·  $place';

    return InkWell(
      key: Key('dashboard_mobile_upcoming_${event.id}'),
      onTap: onTap,
      child: SizedBox(
        height: _rowHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
          child: Row(
            children: [
              _dateBox(),
              const SizedBox(width: 11),
              // Fio dourado vertical entre a data e o conteúdo.
              Container(
                width: 1,
                height: 24,
                color: const Color(0xFFF1BF61).withValues(alpha: 0.26),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.15,
                        letterSpacing: -0.1,
                        color: Color(0xFFF2F2F2),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      when,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w400,
                        height: 1.15,
                        color: Color(0xFF9C9C9C),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: Colors.white.withValues(alpha: 0.42),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filete NEUTRO de 1 px do bloco — o mesmo acabamento dos cartões da Home.
///
/// Antes o contorno era dourado aceso; no acabamento maduro o bloco se separa
/// do fundo por um filete de grafite, e o dourado fica no ícone e na ação.
class _BlockEdgePainter extends CustomPainter {
  const _BlockEdgePainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.hairline,
          AppColors.hairlineDim,
          Color(0xFF333335),
        ],
        stops: [0, 0.55, 1],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BlockEdgePainter oldDelegate) =>
      oldDelegate.radius != radius;
}
