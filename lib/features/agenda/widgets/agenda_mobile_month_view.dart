import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_calendar_builder.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// ABA MÊS — composição MOBILE.
///
/// A folha de planejador da tela larga é desenhada para ~1500px: no celular as
/// células caem para ~30px, os números ficam ilegíveis e a página é cortada.
/// Aqui a MESMA coleção filtrada é desenhada como um calendário compacto de
/// sete colunas — número do dia, marcação de “hoje”, o dia em foco em dourado
/// e um ponto por compromisso REAL daquele dia (a contagem é a dos dados, não
/// uma estimativa). Tocar num dia seleciona esse dia e abre o modo Dia.
///
/// Nenhum provider/regra é criado: os callbacks são os da tela.
class AgendaMobileMonthView extends StatelessWidget {
  const AgendaMobileMonthView({
    super.key,
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.occupancies,
    required this.onSelectDay,
    this.onPreviousMonth,
    this.onNextMonth,
    this.onToday,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selectedDay;
  final List<AgendaOccupancy> occupancies;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback? onPreviousMonth;
  final VoidCallback? onNextMonth;
  final VoidCallback? onToday;

  static const _months = [
    'Janeiro',
    'Fevereiro',
    'Março',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro',
  ];

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Compromissos que cruzam o dia — a MESMA regra de sobreposição da Agenda.
  List<AgendaOccupancy> _itemsFor(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    return occupancies
        .where((item) => item.start.isBefore(end) && item.end.isAfter(start))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Grade começa no domingo da semana que contém o dia 1 — a ordem oficial
    // da feature (Dom→Sáb).
    final leading = first.weekday % 7;
    final cells = <DateTime?>[
      for (var i = 0; i < leading; i++) null,
      for (var day = 1; day <= daysInMonth; day++)
        DateTime(month.year, month.month, day),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    final monthItems = <AgendaOccupancy>[
      for (var day = 1; day <= daysInMonth; day++)
        ..._itemsFor(DateTime(month.year, month.month, day)),
    ];

    return Column(
      key: const Key('agenda_mobile_month'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 2),
          child: Row(
            children: [
              _NavArrow(
                key: const Key('agenda_mobile_month_previous'),
                icon: Icons.arrow_back_ios_new,
                tooltip: 'Mês anterior',
                onTap: onPreviousMonth,
              ),
              Expanded(
                child: Text(
                  '${_months[month.month - 1]} ${month.year}',
                  style: AgendaProTokens.typoDataSerif.copyWith(
                    fontFamily: 'Playfair Display',
                    fontSize: 17,
                    color: AgendaProTokens.textPrimary,
                  ),
                ),
              ),
              if (onToday != null &&
                  (month.month != today.month || month.year != today.year))
                TextButton(
                  key: const Key('agenda_mobile_month_today'),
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
                key: const Key('agenda_mobile_month_next'),
                icon: Icons.arrow_forward_ios,
                tooltip: 'Próximo mês',
                onTap: onNextMonth,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              for (final label in AgendaCalendarBuilder.weekDayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: AgendaProTokens.typoOverline.copyWith(
                        fontSize: 8.5,
                        letterSpacing: 1.1,
                        color: AgendaProTokens.textMuted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(height: 1, color: AgendaProTokens.border),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(
            children: [
              for (var row = 0; row < cells.length ~/ 7; row++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      for (var col = 0; col < 7; col++)
                        Expanded(
                          child: _DayCell(
                            date: cells[row * 7 + col],
                            selected: cells[row * 7 + col] != null &&
                                _sameDay(cells[row * 7 + col]!, selectedDay),
                            isToday: cells[row * 7 + col] != null &&
                                _sameDay(cells[row * 7 + col]!, today),
                            itemCount: cells[row * 7 + col] == null
                                ? 0
                                : _itemsFor(cells[row * 7 + col]!).length,
                            onTap: cells[row * 7 + col] == null
                                ? null
                                : () => onSelectDay(cells[row * 7 + col]!),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Container(height: 1, color: AgendaProTokens.border),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            monthItems.isEmpty
                ? 'Nenhum compromisso neste mês'
                : '${monthItems.length} '
                      '${monthItems.length == 1 ? 'compromisso' : 'compromissos'}'
                      ' neste mês',
            style: AgendaProTokens.typoStatusBar.copyWith(
              fontSize: 10.5,
              color: AgendaProTokens.textMuted,
            ),
          ),
        ),
        // O dia em foco, logo abaixo do calendário: sem isto a aba Mês fica
        // com uma área morta na metade de baixo da tela. É a MESMA seleção e a
        // MESMA coleção — apenas apresentada em linhas compactas.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Row(
            children: [
              Text(
                'DIA SELECIONADO',
                style: AgendaProTokens.typoOverline.copyWith(
                  fontSize: 8.5,
                  letterSpacing: 1.6,
                  color: AgendaProTokens.textMuted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 1, color: AgendaProTokens.border)),
              const SizedBox(width: 8),
              Text(
                '${selectedDay.day}/${selectedDay.month}',
                style: AgendaProTokens.typoStatusBar.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AgendaProTokens.primaryAction,
                ),
              ),
            ],
          ),
        ),
        for (final item in _itemsFor(selectedDay))
          InkWell(
            key: Key('agenda_mobile_month_item_${item.id}'),
            onTap: () => onSelectDay(selectedDay),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 22,
                    margin: const EdgeInsets.only(right: 9),
                    color: item.kind.color,
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${item.start.hour.toString().padLeft(2, '0')}:'
                      '${item.start.minute.toString().padLeft(2, '0')}',
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AgendaProTokens.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AgendaProTokens.typoBody.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AgendaProTokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_itemsFor(selectedDay).isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              'Dia livre',
              style: AgendaProTokens.typoStatusBar.copyWith(
                fontSize: 11.5,
                color: AgendaProTokens.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.selected,
    required this.isToday,
    required this.itemCount,
    required this.onTap,
  });

  final DateTime? date;
  final bool selected;
  final bool isToday;
  final int itemCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final day = date;
    if (day == null) {
      return const SizedBox(height: 44);
    }
    final gold = AgendaProTokens.primaryAction;
    return SizedBox(
      height: 44,
      child: Material(
        color: selected ? gold : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: Key('agenda_mobile_month_day_${day.day}'),
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? gold
                    : isToday
                    ? gold.withValues(alpha: 0.45)
                    : Colors.transparent,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${day.day}',
                  style: AgendaProTokens.typoStatusBar.copyWith(
                    fontSize: 12.5,
                    fontWeight: selected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: selected
                        ? AgendaProTokens.onPrimaryAction
                        : isToday
                        ? gold
                        : AgendaProTokens.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                // Marcação REAL: um ponto por compromisso (até três).
                SizedBox(
                  height: 3,
                  child: itemCount == 0
                      ? null
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < itemCount.clamp(0, 3); i++)
                              Container(
                                width: 3,
                                height: 3,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 0.8,
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected
                                      ? AgendaProTokens.onPrimaryAction
                                      : gold.withValues(alpha: 0.75),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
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
            width: 32,
            height: 32,
            child: Icon(icon, size: 14, color: AgendaProTokens.textSecondary),
          ),
        ),
      ),
    );
  }
}
