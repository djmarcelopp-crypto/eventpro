import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// ABA SEMANA — composição MOBILE.
///
/// A tela larga mostra a semana em sete colunas, o que é correto no desktop e
/// ilegível no celular (as colunas ficam com ~50px e os títulos são cortados).
/// Aqui a MESMA coleção filtrada é apresentada como sete faixas verticais, uma
/// por dia, cada uma com os compromissos REAIS que cruzam aquele dia — inclusive
/// virada de meia-noite, usando a mesma regra de sobreposição da folha do dia.
///
/// Nada é criado: os callbacks são os da tela (selecionar dia, abrir detalhe,
/// navegar semana, voltar para hoje).
class AgendaMobileWeekView extends StatelessWidget {
  const AgendaMobileWeekView({
    super.key,
    required this.day,
    required this.today,
    required this.occupancies,
    required this.onSelectDay,
    required this.onTapOccupancy,
    this.onPreviousWeek,
    this.onNextWeek,
    this.onToday,
  });

  final DateTime day;
  final DateTime today;
  final List<AgendaOccupancy> occupancies;
  final ValueChanged<DateTime> onSelectDay;
  final void Function(AgendaOccupancy occupancy) onTapOccupancy;
  final VoidCallback? onPreviousWeek;
  final VoidCallback? onNextWeek;
  final VoidCallback? onToday;

  static const _weekdaysShort = [
    'SEG',
    'TER',
    'QUA',
    'QUI',
    'SEX',
    'SÁB',
    'DOM',
  ];

  static const _weekdaysLong = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo',
  ];

  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime get _weekStart {
    final date = DateTime(day.year, day.month, day.day);
    return date.subtract(Duration(days: date.weekday - 1));
  }

  /// Compromissos que cruzam o dia — mesma regra de sobreposição da Agenda.
  List<AgendaOccupancy> _itemsFor(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    final items = occupancies
        .where((item) => item.start.isBefore(end) && item.end.isAfter(start))
        .toList()
      ..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });
    return items;
  }

  String get _rangeLabel {
    final start = _weekStart;
    final end = start.add(const Duration(days: 6));
    if (start.month == end.month) {
      return '${start.day} – ${end.day} de ${_months[start.month - 1]}';
    }
    return '${start.day} de ${_months[start.month - 1]} – '
        '${end.day} de ${_months[end.month - 1]}';
  }

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final start = _weekStart;
    final days = List.generate(7, (i) => start.add(Duration(days: i)));

    return Column(
      key: const Key('agenda_mobile_week'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              _NavArrow(
                key: const Key('agenda_mobile_week_previous'),
                icon: Icons.arrow_back_ios_new,
                tooltip: 'Semana anterior',
                onTap: onPreviousWeek,
              ),
              Expanded(
                child: Text(
                  _rangeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AgendaProTokens.typoStatusBar.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AgendaProTokens.textPrimary,
                  ),
                ),
              ),
              if (onToday != null && !_sameDay(day, today))
                TextButton(
                  key: const Key('agenda_mobile_week_today'),
                  onPressed: onToday,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 26),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AgendaProTokens.textMuted,
                  ),
                  child: Text(
                    'HOJE',
                    style: AgendaProTokens.typoOverline.copyWith(
                      fontSize: 9,
                      letterSpacing: 1.4,
                      color: AgendaProTokens.textMuted,
                    ),
                  ),
                ),
              _NavArrow(
                key: const Key('agenda_mobile_week_next'),
                icon: Icons.arrow_forward_ios,
                tooltip: 'Próxima semana',
                onTap: onNextWeek,
              ),
            ],
          ),
        ),
        for (var i = 0; i < days.length; i++)
          _DaySection(
            date: days[i],
            weekday: _weekdaysShort[i],
            weekdayLong: _weekdaysLong[i],
            month: _months[days[i].month - 1],
            selected: _sameDay(days[i], day),
            isToday: _sameDay(days[i], today),
            items: _itemsFor(days[i]),
            timeLabel: _time,
            onSelectDay: onSelectDay,
            onTapOccupancy: onTapOccupancy,
          ),
      ],
    );
  }
}

class _NavArrow extends StatelessWidget {
  const _NavArrow({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 20, color: AgendaProTokens.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.date,
    required this.weekday,
    required this.weekdayLong,
    required this.month,
    required this.selected,
    required this.isToday,
    required this.items,
    required this.timeLabel,
    required this.onSelectDay,
    required this.onTapOccupancy,
  });

  final DateTime date;
  final String weekday;
  final String weekdayLong;
  final String month;
  final bool selected;
  final bool isToday;
  final List<AgendaOccupancy> items;
  final String Function(DateTime) timeLabel;
  final ValueChanged<DateTime> onSelectDay;
  final void Function(AgendaOccupancy occupancy) onTapOccupancy;

  @override
  Widget build(BuildContext context) {
    final gold = AgendaProTokens.primaryAction;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('agenda_mobile_week_day_${date.day}'),
            onTap: () => onSelectDay(date),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Text(
                    weekday,
                    style: AgendaProTokens.typoOverline.copyWith(
                      fontSize: 9,
                      letterSpacing: 1.6,
                      color: selected ? gold : AgendaProTokens.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${date.day}',
                    style: AgendaProTokens.typoStatusBar.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isToday ? gold : AgendaProTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$weekdayLong · $month',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        fontSize: 10,
                        color: AgendaProTokens.textMuted,
                      ),
                    ),
                  ),
                  if (items.isEmpty)
                    Text(
                      '—',
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        fontSize: 11,
                        color: AgendaProTokens.textMuted,
                      ),
                    )
                  else
                    Text(
                      '${items.length}',
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AgendaProTokens.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (items.isNotEmpty) ...[
            for (final item in items)
              _WeekItemRow(
                item: item,
                timeLabel: timeLabel,
                onTap: () => onTapOccupancy(item),
              ),
            const SizedBox(height: 4),
          ],
          Container(height: 1, color: AgendaProTokens.border),
        ],
      ),
    );
  }
}

class _WeekItemRow extends StatelessWidget {
  const _WeekItemRow({
    required this.item,
    required this.timeLabel,
    required this.onTap,
  });

  final AgendaOccupancy item;
  final String Function(DateTime) timeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final venue = item.venue?.trim();
    return InkWell(
      key: Key('agenda_mobile_week_item_${item.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 26,
              margin: const EdgeInsets.only(top: 1, right: 8),
              color: item.kind.color,
            ),
            SizedBox(
              width: 74,
              child: Text(
                '${timeLabel(item.start)} – ${timeLabel(item.end)}',
                style: AgendaProTokens.typoStatusBar.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: AgendaProTokens.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AgendaProTokens.typoBody.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AgendaProTokens.textPrimary,
                    ),
                  ),
                  if (venue != null && venue.isNotEmpty)
                    Text(
                      venue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        fontSize: 9.5,
                        color: AgendaProTokens.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
