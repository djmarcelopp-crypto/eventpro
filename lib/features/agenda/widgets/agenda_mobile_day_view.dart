import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_occupancy_presenter.dart';
import 'agenda_view_mode_toggle.dart';

/// AGENDA — composição MOBILE fiel à referência `05_Agenda.png`.
///
/// Estrutura da prancha, de cima para baixo:
///
///   • cabeçalho com voltar, título e configurações;
///   • CTA dourado “+ Novo evento”;
///   • seletor Dia | Semana | Mês | Lista;
///   • navegação de datas com setas e a data selecionada;
///   • grade vertical 08:00 → 22:00, horários à esquerda e fios horizontais,
///     com os compromissos POSICIONADOS pelo horário inicial e pela duração
///     REAIS;
///   • “Dia livre” quando o dia não tem compromisso;
///   • botão flutuante de adicionar.
///
/// Somente apresentação: recebe a MESMA coleção filtrada, a MESMA seleção de
/// dia e os MESMOS callbacks da composição desktop. Nenhum provider, consulta
/// ou regra de negócio é criada aqui. Nenhum horário é inventado — a grade é
/// apenas uma régua; quem manda no conteúdo é o dado real.
class AgendaMobileDayView extends StatelessWidget {
  const AgendaMobileDayView({
    super.key,
    required this.day,
    required this.today,
    required this.items,
    required this.conflictIds,
    required this.onAdd,
    required this.onTapEvent,
    required this.onSelectDay,
    required this.onToday,
    required this.onPreviousDay,
    required this.onNextDay,
    required this.now,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.onBack,
    this.scopeControls,
    this.otherModeBody,
  });

  final DateTime day;
  final DateTime today;

  /// Compromissos do dia em foco, já filtrados pelo dia e pelo escopo ativo.
  final List<AgendaOccupancy> items;
  final Set<String> conflictIds;
  final VoidCallback onAdd;
  final void Function(AgendaOccupancy occupancy) onTapEvent;
  final ValueChanged<DateTime> onSelectDay;
  final VoidCallback onToday;
  final VoidCallback onPreviousDay;
  final VoidCallback onNextDay;
  final DateTime now;

  /// Modo ativo do seletor Dia | Semana | Mês | Lista.
  final AgendaViewMode viewMode;
  final ValueChanged<AgendaViewMode> onViewModeChanged;

  final VoidCallback onBack;

  /// Console OPERAÇÃO/LIFE + REAL/MASTER — recurso real que a prancha não
  /// desenha, mas que não pode desaparecer da tela estreita.
  final Widget? scopeControls;

  /// Corpo real das demais abas (Semana/Mês/Lista). Construído pela tela com a
  /// MESMA coleção; null mantém apenas o modo Dia.
  final Widget? otherModeBody;

  static const double _hPad = 16.0;

  /// Abaixo desta largura a Agenda usa a composição mobile da referência 05.
  static const double breakpoint = 700.0;

  /// Régua da grade. A janela visível é 08:00–22:00, como na prancha.
  static const int gridStartHour = 8;
  static const int gridEndHour = 22;
  static const double hourHeight = 48.0;

  /// Altura mínima de um compromisso muito curto — abaixo disto o bloco deixa
  /// de ser legível e deixa de ser tocável. Fica abaixo de meia hora na régua
  /// (24px) para que um compromisso de 30 min ocupe EXATAMENTE o seu intervalo.
  static const double minEventHeight = 22.0;

  /// Largura mínima para um bloco dividido em colunas continuar legível em
  /// 430 pt. Abaixo disto (dois ou três simultâneos no iPhone) os blocos são
  /// EMPILHADOS em cartões de largura cheia dentro da faixa do grupo: o título
  /// e o horário voltam a ser lidos de relance, em vez de virarem reticências
  /// de três letras.
  static const double minReadableLaneWidth = 170.0;

  static const _weekdaysLong = [
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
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

  static String time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isToday => _sameDay(day, today);

  String get _dayLabel {
    final base = '${day.day} de ${_months[day.month - 1]}';
    return _isToday
        ? 'Hoje, $base'
        : '${_weekdaysLong[day.weekday - 1]}, $base';
  }

  Future<void> _pickDay(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 5),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AgendaProTokens.primaryAction,
            surface: AgendaProTokens.surfaceVariant,
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked != null) {
      onSelectDay(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final isDayMode = viewMode == AgendaViewMode.day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            _hPad,
            topInset + 4,
            _hPad,
            0,
          ),
          child: _Header(
            onBack: onBack,
            onAdd: onAdd,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(_hPad, 8, _hPad, 0),
          child: _ViewModeSelector(
            value: viewMode,
            onChanged: onViewModeChanged,
          ),
        ),
        if (isDayMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(_hPad - 6, 2, _hPad - 6, 0),
            child: _DateNavigation(
              label: _dayLabel,
              isToday: _isToday,
              onPrevious: onPreviousDay,
              onNext: onNextDay,
              onPick: () => _pickDay(context),
              onToday: onToday,
            ),
          ),
        if (scopeControls != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(_hPad, 2, _hPad, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: IntrinsicWidth(child: scopeControls!),
            ),
          ),
        SizedBox(height: isDayMode ? 4 : 10),
        Expanded(
          child: isDayMode
              ? _DayGrid(
                  key: const Key('agenda_mobile_scroll'),
                  day: day,
                  today: today,
                  now: now,
                  items: items,
                  conflictIds: conflictIds,
                  onTapEvent: onTapEvent,
                  onAdd: onAdd,
                  bottomInset: bottomInset,
                )
              : SingleChildScrollView(
                  key: const Key('agenda_mobile_scroll'),
                  padding: EdgeInsets.fromLTRB(0, 0, 0, 24 + bottomInset),
                  child: otherModeBody ?? const SizedBox.shrink(),
                ),
        ),
      ],
    );
  }
}

/// Cabeçalho da referência: voltar (chevron em círculo) à esquerda e o CTA
/// dourado “+ Novo evento” à direita. O título grande “Agenda” saiu daqui —
/// a tela já é a Agenda, e o espaço que ele ocupava agora pertence ao CTA.
class _Header extends StatelessWidget {
  const _Header({required this.onBack, required this.onAdd});

  final VoidCallback onBack;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          _HeaderIcon(
            key: const Key('agenda_mobile_back'),
            tooltip: 'Voltar',
            icon: Icons.arrow_back_rounded,
            size: 21,
            onTap: onBack,
          ),
          const Spacer(),
          _NewEventButton(onTap: onAdd),
        ],
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.size,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // A seta de voltar é a MESMA caixa de filete dourado das outras cinco
    // telas de módulo — antes era um círculo cinza que só existia aqui.
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AgendaProTokens.primaryAction.withValues(alpha: 0.42),
              ),
            ),
            child: Icon(
              icon,
              size: size,
              color: AgendaProTokens.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// CTA do topo — a MESMA pílula de contorno dourado das outras telas de
/// módulo. Era um bloco de ouro sólido, o elemento mais luminoso da tela.
class _NewEventButton extends StatelessWidget {
  const _NewEventButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gold = AgendaProTokens.primaryAction;
    return SizedBox(
      height: 40,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('agenda_mobile_new_event'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withValues(alpha: 0.55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 16, color: gold),
                const SizedBox(width: 6),
                Text(
                  'Novo evento',
                  style: AgendaProTokens.typoStatusBar.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: gold,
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

/// Seletor Dia | Semana | Mês | Lista — abas reais, ligadas ao modo da Agenda.
class _ViewModeSelector extends StatelessWidget {
  const _ViewModeSelector({required this.value, required this.onChanged});

  final AgendaViewMode value;
  final ValueChanged<AgendaViewMode> onChanged;

  static const _labels = <(AgendaViewMode, String)>[
    (AgendaViewMode.day, 'Dia'),
    (AgendaViewMode.week, 'Semana'),
    (AgendaViewMode.month, 'Mês'),
    (AgendaViewMode.list, 'Lista'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('agenda_view_mode_toggle'),
      height: 36,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AgendaProTokens.border),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _labels.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 14,
                color: AgendaProTokens.border,
              ),
            Expanded(
              child: _ModeTab(
                mode: _labels[i].$1,
                label: _labels[i].$2,
                selected: value == _labels[i].$1,
                onTap: () => onChanged(_labels[i].$1),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AgendaViewMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gold = AgendaProTokens.primaryAction;
    return InkWell(
      key: Key('agenda_mobile_mode_${mode.name}'),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                style: AgendaProTokens.typoStatusBar.copyWith(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 0.3,
                  color: selected ? gold : AgendaProTokens.textMuted,
                ),
              ),
            ),
          ),
          // Sublinhado do modo ativo, colado ao fio da base.
          Container(
            height: 2,
            color: selected ? gold : Colors.transparent,
          ),
        ],
      ),
    );
  }
}

/// Navegação de datas: ‹ data selecionada ›, com toque no rótulo abrindo o
/// calendário real e um atalho “HOJE” quando o dia em foco não é hoje.
class _DateNavigation extends StatelessWidget {
  const _DateNavigation({
    required this.label,
    required this.isToday,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    required this.onToday,
  });

  final String label;
  final bool isToday;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPick;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          _ArrowButton(
            key: const Key('agenda_previous_day_button'),
            icon: Icons.chevron_left_rounded,
            tooltip: 'Dia anterior',
            onTap: onPrevious,
          ),
          Expanded(
            child: InkWell(
              key: const Key('agenda_today_button'),
              onTap: onPick,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AgendaProTokens.typoStatusBar.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          color: isToday
                              ? AgendaProTokens.primaryAction
                              : AgendaProTokens.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 15,
                      color: AgendaProTokens.primaryAction.withValues(
                        alpha: 0.8,
                      ),
                    ),
                    const Spacer(),
                    if (!isToday)
                      TextButton(
                        onPressed: onToday,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 26),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          foregroundColor: AgendaProTokens.textMuted,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
                  ],
                ),
              ),
            ),
          ),
          _ArrowButton(
            key: const Key('agenda_next_day_button'),
            icon: Icons.chevron_right_rounded,
            tooltip: 'Próximo dia',
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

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

/// GRADE DO DIA — régua de 08:00 a 22:00 com os compromissos posicionados
/// pelo horário e pela duração reais.
class _DayGrid extends StatelessWidget {
  const _DayGrid({
    super.key,
    required this.day,
    required this.today,
    required this.now,
    required this.items,
    required this.conflictIds,
    required this.onTapEvent,
    required this.onAdd,
    required this.bottomInset,
  });

  final DateTime day;
  final DateTime today;
  final DateTime now;
  final List<AgendaOccupancy> items;
  final Set<String> conflictIds;
  final void Function(AgendaOccupancy occupancy) onTapEvent;
  final VoidCallback onAdd;
  final double bottomInset;

  static const double _gutter = 52.0;

  @override
  Widget build(BuildContext context) {
    final dayStart = DateTime(day.year, day.month, day.day, 8);
    final dayEnd = DateTime(day.year, day.month, day.day, 22);
    final hourCount = 22 - 8;
    // A régua, os rótulos de hora, a linha do "agora" e os compromissos usam a
    // MESMA altura de hora. Havia aqui um 56 fixo que só valia para os blocos:
    // a régua era desenhada a 48 e os eventos a 56, então cada hora empurrava
    // o compromisso ~8px para baixo do horário real (10:30 caía perto de 11:00).
    const hourHeight = AgendaMobileDayView.hourHeight;
    final gridHeight = hourCount * hourHeight;

    final placed = <_PlacedEvent>[];
    final outside = <AgendaOccupancy>[];
    for (final item in items) {
      final rawStart = item.start;
      final rawEnd = item.end;
      // Fora da janela da grade: nada é inventado nem escondido — o
      // compromisso aparece numa faixa própria acima da régua.
      if (!rawEnd.isAfter(dayStart) || !rawStart.isBefore(dayEnd)) {
        outside.add(item);
        continue;
      }
      final start = rawStart.isBefore(dayStart) ? dayStart : rawStart;
      final end = rawEnd.isAfter(dayEnd) ? dayEnd : rawEnd;
      final top = start.difference(dayStart).inMinutes / 60.0 * hourHeight;
      final rawHeight = end.difference(start).inMinutes / 60.0 * hourHeight;
      final height = math.min(
        math.max(rawHeight, AgendaMobileDayView.minEventHeight),
        math.max(gridHeight - top, AgendaMobileDayView.minEventHeight),
      );
      placed.add(
        _PlacedEvent(
          item: item,
          top: top,
          height: height,
          crossesMidnight: !_sameDay(rawStart, rawEnd) && rawEnd.isAfter(dayEnd),
        ),
      );
    }

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            2,
            16,
            76 + bottomInset,
          ),
          children: [
            if (outside.isNotEmpty)
              _OutsideWindowStrip(items: outside, onTapEvent: onTapEvent),
            SizedBox(
              height: gridHeight + 14,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _gutter,
                    child: _HourLabels(
                      startHour: 8,
                      hourCount: hourCount,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // As colunas dependem da largura REAL da régua: no
                        // iPhone três simultâneos dariam blocos de 110 pt, onde
                        // o título vira "Casa…". A distribuição é decidida aqui,
                        // com a largura em mãos.
                        _assignLanes(placed, constraints.maxWidth);
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _GridLines(
                              hourCount: hourCount,
                              height: gridHeight,
                            ),
                            if (placed.isEmpty)
                              Positioned.fill(
                                top: 24,
                                bottom: 24,
                                child: _FreeDay(onAdd: onAdd),
                              )
                            else
                              for (final event in placed)
                                Positioned(
                                  top: event.stacked
                                      ? event.stackTop
                                      : event.top,
                                  left: event.stacked
                                      ? 0
                                      : event.lane *
                                              (constraints.maxWidth /
                                                  event.laneCount) +
                                          event.lane * 3,
                                  width: event.stacked
                                      ? constraints.maxWidth
                                      : (constraints.maxWidth /
                                              event.laneCount) -
                                          4,
                                  height: event.stacked
                                      ? event.stackHeight
                                      : event.height,
                                  child: _EventBlock(
                                    event: event,
                                    // Coluna dividida entre eventos
                                    // simultâneos: o bloco perde o local e
                                    // fica no essencial (título + horário).
                                    narrow:
                                        !event.stacked && event.laneCount > 1,
                                    hasConflict: conflictIds.contains(
                                      event.item.id,
                                    ),
                                    onTap: () => onTapEvent(event.item),
                                  ),
                                ),
                            // “Agora” só quando o dia em foco é hoje e o
                            // relógio está dentro da janela da régua.
                            if (_sameDay(day, today))
                              _NowLine(
                                now: now,
                                dayStart: dayStart,
                                dayEnd: dayEnd,
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Distribui os compromissos simultâneos em colunas, para que dois eventos
  /// no mesmo horário fiquem lado a lado em vez de um cobrir o outro.
  ///
  /// Agrupa primeiro os blocos que se sobrepõem (um “cluster”) e só então
  /// distribui as colunas dentro dele: assim a largura é sempre a do grupo, e
  /// não a do dia inteiro.
  ///
  /// Quando a coluna fica estreita demais para ler (iPhone com dois ou três
  /// simultâneos), as colunas dão lugar a cartões EMPILHADOS de largura cheia
  /// dentro da faixa do próprio grupo. A grade continua sendo a referência de
  /// horário; o que muda é que o título e o intervalo voltam a caber.
  void _assignLanes(List<_PlacedEvent> placed, double availableWidth) {
    placed.sort((a, b) {
      final byTop = a.top.compareTo(b.top);
      return byTop != 0 ? byTop : b.height.compareTo(a.height);
    });

    var index = 0;
    while (index < placed.length) {
      final clusterTop = placed[index].top;
      var clusterEnd = placed[index].top + placed[index].height;
      final cluster = <_PlacedEvent>[placed[index]];
      var cursor = index + 1;
      while (cursor < placed.length && placed[cursor].top < clusterEnd) {
        cluster.add(placed[cursor]);
        clusterEnd = math.max(
          clusterEnd,
          placed[cursor].top + placed[cursor].height,
        );
        cursor++;
      }
      final laneBottoms = <double>[];
      for (final event in cluster) {
        var lane = laneBottoms.indexWhere((bottom) => bottom <= event.top + 1);
        if (lane == -1) {
          laneBottoms.add(event.top + event.height);
          lane = laneBottoms.length - 1;
        } else {
          laneBottoms[lane] = event.top + event.height;
        }
        event.lane = lane;
      }
      final laneCount = math.max(laneBottoms.length, 1);
      final laneWidth = availableWidth / laneCount;
      for (final event in cluster) {
        event.laneCount = laneCount;
      }

      if (laneCount > 1 && laneWidth < AgendaMobileDayView.minReadableLaneWidth) {
        // Um cartão por compromisso, empilhados a partir do início do grupo.
        // A altura é a fatia justa da faixa do grupo, com piso de leitura e
        // teto para não transformar dois eventos de 8h em dois paredões.
        final span = math.max(clusterEnd - clusterTop, 1.0);
        final cardHeight = (span / cluster.length).clamp(46.0, 72.0);
        for (var i = 0; i < cluster.length; i++) {
          cluster[i]
            ..stacked = true
            ..stackTop = clusterTop + i * cardHeight
            ..stackHeight = cardHeight;
        }
      }
      index = cursor;
    }
  }
}

/// Compromisso já posicionado na régua.
class _PlacedEvent {
  _PlacedEvent({
    required this.item,
    required this.top,
    required this.height,
    required this.crossesMidnight,
  });

  final AgendaOccupancy item;
  final double top;
  final double height;

  /// Verdadeiro quando o compromisso atravessa a meia-noite e continua depois
  /// das 22:00: o bloco é recortado pela régua, o dado não.
  final bool crossesMidnight;

  int lane = 0;
  int laneCount = 1;

  /// Verdadeiro quando o grupo foi empilhado em cartões de largura cheia.
  bool stacked = false;
  double stackTop = 0;
  double stackHeight = 0;
}

/// Horários à esquerda, alinhados AO fio da hora (não ao centro da faixa).
class _HourLabels extends StatelessWidget {
  const _HourLabels({required this.startHour, required this.hourCount});

  final int startHour;
  final int hourCount;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i <= hourCount; i++)
          Positioned(
            top: i * AgendaMobileDayView.hourHeight - 7,
            right: 10,
            child: Text(
              '${(startHour + i).toString().padLeft(2, '0')}:00',
              style: AgendaProTokens.typoStatusBar.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: AgendaProTokens.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}

/// Fios horizontais de hora + a régua vertical que separa o gutter.
class _GridLines extends StatelessWidget {
  const _GridLines({required this.hourCount, required this.height});

  final int hourCount;
  final double height;

  @override
  Widget build(BuildContext context) {
    final line = AgendaProTokens.border;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i <= hourCount; i++)
          Positioned(
            top: i * AgendaMobileDayView.hourHeight,
            left: 0,
            right: 0,
            child: Container(
              height: 1,
              // O fio do fecho (22:00) é mais discreto: a régua termina ali.
              color: i == hourCount ? line.withValues(alpha: 0.55) : line,
            ),
          ),
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
          child: Container(width: 1, color: line),
        ),
      ],
    );
  }
}

/// Bloco do compromisso. O conteúdo se adapta à ALTURA real do bloco: muito
/// curto mostra só a faixa de horário + título; alto abre espaço para o local.
class _EventBlock extends StatelessWidget {
  const _EventBlock({
    required this.event,
    required this.hasConflict,
    required this.onTap,
    this.narrow = false,
  });

  final _PlacedEvent event;
  final bool hasConflict;
  final VoidCallback onTap;

  /// Bloco em coluna dividida (dois ou mais compromissos simultâneos).
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final item = event.item;
    final color = item.kind.color;
    final venue = item.venue?.trim();
    // A altura que o cartão REALMENTE ocupa na tela (no grupo empilhado ela é
    // a fatia do grupo, não a duração do compromisso).
    final cardHeight = event.stacked ? event.stackHeight : event.height;
    // Cartão empilhado (grupo de simultâneos no iPhone) também usa a faixa de
    // uma linha: largura cheia comporta o título inteiro ao lado do horário.
    final dense = cardHeight < 40 || (event.stacked && cardHeight < 60);
    // Em coluna estreita o local nunca caberia: some o dado secundário, ficam
    // o título e o horário — o que o usuário precisa para reconhecer o
    // compromisso no meio de dois simultâneos.
    final medium = cardHeight < 66 || narrow;
    final start = AgendaMobileDayView.time(item.start);
    final end = AgendaMobileDayView.time(item.end);

    return Semantics(
      button: true,
      label:
          '${item.title}, ${item.kind.label}, $start às $end'
          '${venue != null && venue.isNotEmpty ? ', $venue' : ''}',
      child: Material(
        key: Key('agenda_mobile_grid_event_${item.id}'),
        color: AgendaProTokens.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AgendaProTokens.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 3, color: color),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      7,
                      dense ? 2 : 5,
                      6,
                      dense ? 2 : 5,
                    ),
                    child: dense
                        ? Row(
                            children: [
                              Text(
                                // O cartão empilhado representa um intervalo
                                // inteiro espremido na faixa do grupo: o
                                // horário completo é o que situa o compromisso.
                                event.stacked ? '$start – $end' : start,
                                style: _timeStyle,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _titleStyle(11.5),
                                ),
                              ),
                              if (hasConflict)
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 12,
                                  color: AgendaProTokens.statusConflict,
                                ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.title,
                                maxLines: medium ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: _titleStyle(12.5),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '$start – $end'
                                '${event.crossesMidnight ? ' · contínuo' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _timeStyle,
                              ),
                              if (!medium &&
                                  venue != null &&
                                  venue.isNotEmpty) ...[
                                const SizedBox(height: 1),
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
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _titleStyle(double fontSize) => AgendaProTokens.typoBody.copyWith(
    fontSize: fontSize,
    fontWeight: FontWeight.w600,
    height: 1.15,
    color: AgendaProTokens.textPrimary,
  );

  TextStyle get _timeStyle => AgendaProTokens.typoStatusBar.copyWith(
    fontSize: 9.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    // O tempo é neutro: a cor semântica do compromisso vive na barra à
    // esquerda, mantendo a identidade preta e dourada da prancha.
    color: AgendaProTokens.textSecondary,
  );
}

/// Linha do “agora” — só com o relógio REAL e só dentro da janela da grade.
class _NowLine extends StatelessWidget {
  const _NowLine({
    required this.now,
    required this.dayStart,
    required this.dayEnd,
  });

  final DateTime now;
  final DateTime dayStart;
  final DateTime dayEnd;

  @override
  Widget build(BuildContext context) {
    if (now.isBefore(dayStart) || now.isAfter(dayEnd)) {
      return const SizedBox.shrink();
    }
    final top =
        now.difference(dayStart).inMinutes / 60.0 *
        AgendaMobileDayView.hourHeight;
    final gold = AgendaProTokens.primaryAction;
    return Positioned(
      top: top,
      left: -3,
      right: 0,
      child: IgnorePointer(
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: gold),
            ),
            Expanded(child: Container(height: 1, color: gold)),
          ],
        ),
      ),
    );
  }
}

/// Faixa honesta para compromissos fora da janela 08:00–22:00: aparecem com o
/// horário real, continuam tocáveis e não somem da tela.
class _OutsideWindowStrip extends StatelessWidget {
  const _OutsideWindowStrip({
    required this.items,
    required this.onTapEvent,
  });

  final List<AgendaOccupancy> items;
  final void Function(AgendaOccupancy occupancy) onTapEvent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('agenda_mobile_outside_window'),
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FORA DA GRADE · 08:00–22:00',
            style: AgendaProTokens.typoOverline.copyWith(
              fontSize: 8.5,
              letterSpacing: 1.4,
              color: AgendaProTokens.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          for (final item in items)
            InkWell(
              key: Key('agenda_mobile_outside_${item.id}'),
              onTap: () => onTapEvent(item),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  children: [
                    Text(
                      AgendaMobileDayView.time(item.start),
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AgendaProTokens.primaryAction,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AgendaProTokens.typoBody.copyWith(
                          fontSize: 11.5,
                          color: AgendaProTokens.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// “Dia livre” — estado da prancha quando não há compromisso no dia.
class _FreeDay extends StatelessWidget {
  const _FreeDay({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        key: const Key('agenda_mobile_free_day'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 1,
            color: AgendaProTokens.primaryAction.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 14),
          Text(
            'Dia livre',
            style: AgendaProTokens.typoDataSerif.copyWith(
              fontFamily: 'Playfair Display',
              fontSize: 21,
              color: AgendaProTokens.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Nenhum compromisso neste dia.',
            textAlign: TextAlign.center,
            style: AgendaProTokens.typoStatusBar.copyWith(
              fontSize: 11.5,
              color: AgendaProTokens.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          _FreeDayAddButton(onTap: onAdd),
        ],
      ),
    );
  }
}

/// Botão "Novo evento" do estado de dia livre.
///
/// O FAB dourado flutuante saiu: ele repetia o CTA do topo (mesma ação, dois
/// botões) e era a segunda superfície de ouro sólida da tela.
class _FreeDayAddButton extends StatelessWidget {
  const _FreeDayAddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gold = AgendaProTokens.primaryAction;
    return SizedBox(
      height: 38,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('agenda_mobile_fab'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withValues(alpha: 0.55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 16, color: gold),
                const SizedBox(width: 6),
                Text(
                  'Novo evento',
                  style: AgendaProTokens.typoStatusBar.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: gold,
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

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
