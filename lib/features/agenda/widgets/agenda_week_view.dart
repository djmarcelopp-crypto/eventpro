import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// ABA SEMANA — os sete dias da semana em colunas (Domingo → Sábado), cada um
/// com os compromissos REAIS que cruzam aquele dia.
///
/// A aba consome a MESMA coleção filtrada da Agenda (OPERAÇÃO x LIFE) e a MESMA
/// regra de sobreposição da folha do dia: um compromisso aparece em TODOS os
/// dias que ele cruza (inclusive virada de meia-noite), com o horário recortado
/// pelo dia — nunca uma cópia fictícia.
///
/// Navegação: setas para a semana anterior/seguinte e "Hoje". O dia em foco é o
/// mesmo das outras abas; tocar num compromisso seleciona o dia e abre o
/// detalhe existente, e o cabeçalho do dia leva à folha do dia.
class AgendaWeekView extends StatelessWidget {
  const AgendaWeekView({
    super.key,
    required this.day,
    required this.occupancies,
    required this.onSelectDay,
    required this.onTapOccupancy,
    required this.onOpenDay,
    this.onPreviousWeek,
    this.onNextWeek,
    this.onToday,
    this.height,
    this.scopeControls,
  });

  /// Dia de referência — a semana exibida é a que o contém.
  final DateTime day;
  final List<AgendaOccupancy> occupancies;
  final ValueChanged<DateTime> onSelectDay;
  final void Function(AgendaOccupancy occupancy) onTapOccupancy;
  final ValueChanged<DateTime> onOpenDay;
  final VoidCallback? onPreviousWeek;
  final VoidCallback? onNextWeek;
  final VoidCallback? onToday;

  /// Altura do corpo da Agenda. Quando informada, a grade PREENCHE a altura
  /// (sete colunas iguais, como um quadro semanal) e cada coluna rola por
  /// dentro se houver mais compromissos do que cabe. Sem ela, a vista usa a
  /// altura natural (harness/widget isolado).
  final double? height;

  /// Seletor de escopo/fonte — a referência não o mostra na faixa de comando,
  /// então ele vive no cabeçalho da vista.
  final Widget? scopeControls;

  static const _weekDayLabels = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];

  @override
  Widget build(BuildContext context) {
    final start = _weekStart(day);
    final days = List.generate(7, (i) => start.add(Duration(days: i)));
    final weekIsEmpty = days.every((date) => _itemsFor(date).isEmpty);

    final board = Container(
      key: const Key('agenda_week_view'),
      padding: const EdgeInsets.all(14),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusChassis,
        shadows: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Duas colunas em telas estreitas: sete colunas de cards não cabem.
          final columns = constraints.maxWidth < 900 ? 2 : 7;
          final rows = (7 / columns).ceil();
          // Com altura definida pelo corpo da tela, a grade PREENCHE a área
          // (nenhuma faixa solta no topo). A expansão exige altura finita — o
          // harness isolado continua no modo natural.
          final fill = constraints.hasBoundedHeight && height != null;

          Widget rowOf(int row) {
            return Row(
              crossAxisAlignment: fill
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.start,
              children: [
                for (var col = 0; col < columns; col++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: col == columns - 1 ? 0 : 10,
                      ),
                      child: row * columns + col < days.length
                          ? _column(
                              days[row * columns + col],
                              row * columns + col,
                              expand: fill,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(days),
              if (weekIsEmpty) ...[
                const SizedBox(height: 12),
                _emptyWeekBanner(),
              ],
              const SizedBox(height: 12),
              if (fill)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var row = 0; row < rows; row++) ...[
                        if (row > 0) const SizedBox(height: 12),
                        Expanded(child: rowOf(row)),
                      ],
                    ],
                  ),
                )
              else
                for (var row = 0; row < rows; row++) ...[
                  if (row > 0) const SizedBox(height: 12),
                  // Sem IntrinsicHeight: o card compacto e o cabeçalho do dia
                  // têm altura própria. (IntrinsicHeight + LayoutBuilder interno
                  // quebrava o layout e deixava a aba vazia.)
                  rowOf(row),
                ],
            ],
          );
        },
      ),
    );

    if (height == null) return board;
    return SizedBox(height: height, child: board);
  }

  Widget _header(List<DateTime> days) {
    final title = Text(
      'SEMANA DE ${_rangeLabel(days)}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AgendaProTokens.typoOverline.copyWith(
        color: AgendaProTokens.textSecondary,
        letterSpacing: 2.0,
      ),
    );

    final nav = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _navButton(
          key: const Key('agenda_week_previous'),
          icon: Icons.chevron_left_rounded,
          tooltip: 'Semana anterior',
          onPressed: onPreviousWeek,
        ),
        const SizedBox(width: 4),
        _navButton(
          key: const Key('agenda_week_next'),
          icon: Icons.chevron_right_rounded,
          tooltip: 'Próxima semana',
          onPressed: onNextWeek,
        ),
        const SizedBox(width: 10),
        _todayButton(),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // CELULAR: título + navegação + seletor de escopo + "Hoje" numa única
        // linha não cabem (estouro de 122px a 430px). O seletor de escopo desce
        // para a própria linha em vez de esmagar ou cortar qualquer controle.
        final stacked = constraints.maxWidth < 620;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 4),
                  nav,
                ],
              ),
              if (scopeControls != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: scopeControls!,
                ),
              ],
            ],
          );
        }
        return Row(
          children: [
            _navButton(
              key: const Key('agenda_week_previous'),
              icon: Icons.chevron_left_rounded,
              tooltip: 'Semana anterior',
              onPressed: onPreviousWeek,
            ),
            const SizedBox(width: 4),
            Expanded(child: title),
            const SizedBox(width: 4),
            _navButton(
              key: const Key('agenda_week_next'),
              icon: Icons.chevron_right_rounded,
              tooltip: 'Próxima semana',
              onPressed: onNextWeek,
            ),
            if (scopeControls != null) ...[
              scopeControls!,
              const SizedBox(width: 12),
            ],
            const SizedBox(width: 10),
            _todayButton(),
          ],
        );
      },
    );
  }

  Widget _navButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: IconButton(
        key: key,
        onPressed: onPressed,
        tooltip: tooltip,
        iconSize: 20,
        visualDensity: VisualDensity.compact,
        color: AgendaProTokens.textSecondary,
        icon: Icon(icon),
      ),
    );
  }

  Widget _todayButton() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('agenda_week_today'),
        onTap: onToday,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
            border: Border.all(
              color: AgendaProTokens.primaryAction.withValues(alpha: 0.45),
            ),
          ),
          child: Text(
            'Hoje',
            style: TextStyle(
              fontSize: 12,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: AgendaProTokens.primaryAction,
            ),
          ),
        ),
      ),
    );
  }

  /// Semana sem nenhum compromisso: estado DECLARADO, não tela em branco.
  Widget _emptyWeekBanner() {
    return Container(
      key: const Key('agenda_week_empty'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AgendaProTokens.surfaceVariant.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        border: Border.all(color: AgendaProTokens.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 18,
            color: AgendaProTokens.primaryAction.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nenhum compromisso nesta semana.',
              style: AgendaProTokens.typoBody.copyWith(
                fontSize: 12.5,
                color: AgendaProTokens.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _column(DateTime date, int index, {bool expand = false}) {
    final items = _itemsFor(date);
    final isSelected = _isSameDay(date, day);
    final isToday = _isSameDay(date, DateTime.now());

    final list = items.isEmpty
        ? Text(
            '—',
            style: AgendaProTokens.typoStatusBar.copyWith(
              color: AgendaProTokens.textMuted.withValues(alpha: 0.6),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in items) ...[
                _WeekEventCard(
                  key: Key('agenda_week_item_${_dateKey(date)}_${item.id}'),
                  occupancy: item,
                  day: date,
                  onTap: () {
                    onSelectDay(date);
                    onTapOccupancy(item);
                  },
                ),
                const SizedBox(height: 6),
              ],
            ],
          );

    return Container(
      key: Key('agenda_week_day_${_dateKey(date)}'),
      constraints: expand ? null : const BoxConstraints(minHeight: 196),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xFF1C1A17)
            : AgendaProTokens.surfaceVariant.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusCard),
        border: Border.all(
          color: isSelected
              ? AgendaProTokens.primaryAction.withValues(alpha: 0.55)
              : AgendaProTokens.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => onOpenDay(date),
            borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Text(
                    _weekDayLabels[index % 7],
                    style: AgendaProTokens.typoStatusBar.copyWith(
                      color: isSelected
                          ? AgendaProTokens.primaryAction
                          : AgendaProTokens.textMuted,
                      fontSize: 10,
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    date.day.toString().padLeft(2, '0'),
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.0,
                      fontWeight: FontWeight.w500,
                      color: isToday
                          ? AgendaProTokens.primaryAction
                          : AgendaProTokens.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (items.isNotEmpty)
                    Text(
                      '${items.length}',
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        color: AgendaProTokens.textMuted,
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (expand)
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: list,
              ),
            )
          else
            list,
        ],
      ),
    );
  }

  List<AgendaOccupancy> _itemsFor(DateTime date) {
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final items = occupancies
        .where((o) => o.start.isBefore(dayEnd) && o.end.isAfter(dayStart))
        .toList(growable: false);
    items.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      return byStart != 0 ? byStart : a.id.compareTo(b.id);
    });
    return items;
  }

  static DateTime _weekStart(DateTime day) {
    final base = DateTime(day.year, day.month, day.day);
    return base.subtract(Duration(days: base.weekday % 7));
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _dateKey(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }

  static String _rangeLabel(List<DateTime> days) {
    const months = [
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
    final first = days.first;
    final last = days.last;
    return '${first.day.toString().padLeft(2, '0')} '
        '${months[first.month - 1]} — ${last.day.toString().padLeft(2, '0')} '
        '${months[last.month - 1]} ${last.year}';
  }
}

/// Card compacto da semana — mesma linguagem do card da folha do dia (borda
/// quente, filete dourado à esquerda, título branco, hora dourada e local
/// discreto), porém denso o bastante para conviver em sete colunas.
class _WeekEventCard extends StatelessWidget {
  const _WeekEventCard({
    super.key,
    required this.occupancy,
    required this.day,
    required this.onTap,
  });

  final AgendaOccupancy occupancy;
  final DateTime day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    // Horário RECORTADO pelo dia: num compromisso que virou a noite, o dia
    // seguinte mostra "00:00 → 05:00" (ou "24:00" quando termina depois).
    final start = occupancy.start.isBefore(dayStart)
        ? dayStart
        : occupancy.start;
    final end = occupancy.end.isAfter(dayEnd) ? dayEnd : occupancy.end;
    final endLabel = occupancy.end.isAfter(dayEnd)
        ? '24:00'
        : _hm(end);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
          decoration: BoxDecoration(
            color: const Color(0xFF0D0D0D),
            borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
            border: Border.all(
              color: AgendaProTokens.primaryAction.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 2.5,
                height: 42,
                margin: const EdgeInsets.only(right: 7),
                decoration: BoxDecoration(
                  color: occupancy.kind.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_hm(start)}–$endLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        color: AgendaProTokens.primaryAction.withValues(
                          alpha: 0.9,
                        ),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      occupancy.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.22,
                        fontWeight: FontWeight.w600,
                        color: AgendaProTokens.textPrimary,
                      ),
                    ),
                    if (occupancy.venue != null &&
                        occupancy.venue!.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        occupancy.venue!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.2,
                          color: AgendaProTokens.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _hm(DateTime value) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)}';
  }
}
