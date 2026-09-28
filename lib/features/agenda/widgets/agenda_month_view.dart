import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_calendar_builder.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// PLAY 025 — VISTA MENSAL (modo "Mês" do Dia | Mês | Lista).
///
/// Calendário mensal ampliado da Agenda. Preserva a identidade visual dos
/// módulos usinados (mesmo material/metal do calendário compacto), porém em
/// grade de 7 colunas dedicada ao mês visível ([AgendaScreen] já deriva
/// [occupancies] da coleção única filtrada pelo modo ativo).
///
/// Cada dia com compromissos exibe os pilotos semânticos (LEDs) e, ao
/// clicar, o dia é selecionado ([onSelectDay]) — a Agenda, a IA, contadores e
/// indicadores reagem à MESMA seleção.
class AgendaMonthView extends StatelessWidget {
  const AgendaMonthView({
    super.key,
    required this.month,
    required this.occupancies,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final DateTime month;
  final List<AgendaOccupancy> occupancies;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  /// §1 — ordem OFICIAL Dom→Sáb, da fonte única da feature.
  static const _weekDays = AgendaCalendarBuilder.weekDayLabels;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('agenda_month_view'),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusChassis,
        shadows: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'MÊS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AgendaProTokens.primaryAction,
                  letterSpacing: 2.4,
                ),
              ),
              Text(
                _monthLabel(month).toUpperCase(),
                style: AgendaProTokens.typoOverline.copyWith(
                  color: AgendaProTokens.textSecondary,
                  letterSpacing: 1.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: _weekDays
                .map(
                  (label) => Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        color: AgendaProTokens.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final gridStart = AgendaCalendarBuilder.gridStartFor(month);
              final cell = _buildMonthCells(gridStart);
              return GridView.builder(
                key: const Key('agenda_month_grid'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cell.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  // PLAY 024 §8 — mais respiro entre células para leitura em
                  // notebook.
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 10,
                  // §4/§6 — altura confortável COM TETO ampliado (MASTER
                  // REFERENCE): o Calendário em modo Mês também é maior e
                  // legível, sem virar gigante em telas largas.
                  mainAxisExtent: ((constraints.maxWidth - 48) / 7).clamp(
                    44.0,
                    68.0,
                  ),
                ),
                itemBuilder: (context, index) => cell[index],
              );
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMonthCells(DateTime gridStart) {
    // §1 — grade DOMINGO-first, com o mesmo número de células da grade oficial.
    final total = AgendaCalendarBuilder.gridLengthFor(month);
    final cells = <Widget>[];
    for (var i = 0; i < total; i++) {
      final day = gridStart.add(Duration(days: i));
      cells.add(_buildDayCell(day));
    }
    return cells;
  }

  Widget _buildDayCell(DateTime day) {
    final inMonth = day.month == month.month && day.year == month.year;
    final selected = _sameDay(day, selectedDay);
    final items = occupancies
        .where(
          (o) =>
              o.start.isBefore(day.add(const Duration(days: 1))) &&
              o.end.isAfter(day),
        )
        .toList(growable: false);
    final hasConflict = _hasConflict(items);

    return Material(
      color: inMonth ? AgendaProTokens.surfaceVariant : Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        side: selected
            ? const BorderSide(
                color: AgendaProTokens.primaryAction,
                width: AgendaProTokens.borderFocus,
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('agenda_month_day_${_dateKey(day)}'),
        // §9 — dias de meses vizinhos também navegam: selecionam a data e o
        // calendário passa para o mês daquele dia.
        onTap: () => onSelectDay(day),
        // PLAY 024 §9 — hover com glow suave (interação, nunca contínuo).
        hoverColor: AgendaProTokens.interaction.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        splashColor: AgendaProTokens.interaction.withValues(alpha: 0.04),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${day.day}',
                    // PLAY 024 §8 — legibilidade no notebook: número maior,
                    // peso mais forte e contraste elevado.
                    style: AgendaProTokens.typoBody.copyWith(
                      color: !inMonth
                          ? AgendaProTokens.textMuted.withValues(alpha: 0.35)
                          : selected
                          ? AgendaProTokens.textPrimary
                          : AgendaProTokens.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      height: 1,
                    ),
                  ),
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 6,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < items.length && i < 3; i++) ...[
                            Container(
                              width: 5,
                              height: 5,
                              margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: items[i].kind.color,
                                boxShadow: AgendaProTokens.ledEmission(
                                  items[i].kind.color,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // PLAY 024 §11 — conflito: pequeno ponto dourado discreto no
            // canto, facilitando localizar sem dominar a célula.
            if (inMonth && hasConflict)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AgendaProTokens.primaryAction.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: AgendaProTokens.ledEmissionSubtle(
                      AgendaProTokens.primaryAction,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool _hasConflict(List<AgendaOccupancy> items) {
    for (var i = 0; i < items.length; i++) {
      final a = items[i];
      if (items.any(
        (b) =>
            !identical(a, b) &&
            a.start.isBefore(b.end) &&
            b.start.isBefore(a.end),
      )) {
        return true;
      }
    }
    return false;
  }

  String _monthLabel(DateTime date) {
    const months = [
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
    return '${months[date.month - 1]} ${date.year}';
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _dateKey(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}
