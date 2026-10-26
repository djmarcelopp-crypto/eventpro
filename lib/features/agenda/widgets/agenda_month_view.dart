import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_calendar_builder.dart';
import '../utils/agenda_occupancy_presenter.dart';
import 'agenda_notebook_sheet.dart';

/// VISTA MENSAL — a MESMA folha de caderno do modo Dia.
///
/// O mês não é um painel de chassi com células em caixas: é uma página do
/// mesmo caderno (`Mockup da Agenda OPPER PRO`). Por isso a vista herda o
/// papel texturizado, as argolas douradas da lombada, a costura e o corte
/// dourado de [AgendaNotebookSheet] — a identidade do módulo é uma só.
///
/// A grade é de PLANEJADOR, não de caixas:
///   • os dias do mês são tinta sobre o papel (sem cartão por célula);
///   • o número do dia é serifado, como a data da folha do dia;
///   • cada semana é fechada por um fio fino — a régua do planejador;
///   • sábado e domingo recebem uma leve faixa mais escura (fim de semana);
///   • os compromissos entram como chips com horário, título e LED semântico;
///   • o rodapé fecha a página com o resumo REAL do mês (compromissos e dias
///     com agenda), que é o que elimina o vazio da base.
class AgendaMonthView extends StatelessWidget {
  const AgendaMonthView({
    super.key,
    required this.month,
    required this.occupancies,
    required this.selectedDay,
    required this.onSelectDay,
    this.onPreviousMonth,
    this.onNextMonth,
    this.onToday,
    this.height,
    this.scopeControls,
  });

  final DateTime month;
  final List<AgendaOccupancy> occupancies;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onSelectDay;

  /// Navegação do mês visível. Sem elas a vista ainda funciona (somente
  /// exibição), mas a tela sempre injeta as três — a navegação é funcional.
  final VoidCallback? onPreviousMonth;
  final VoidCallback? onNextMonth;
  final VoidCallback? onToday;

  /// Altura do corpo da Agenda. Quando informada, a GRADE cresce para ocupar
  /// a área (células maiores, nenhuma faixa solta no topo). Sem ela, o grid
  /// usa a altura natural (harness isolado).
  final double? height;

  /// Seletor de escopo/fonte — a referência não o mostra na faixa de comando,
  /// então ele vive no cabeçalho da vista.
  final Widget? scopeControls;

  /// §1 — ordem OFICIAL Dom→Sáb, da fonte única da feature.
  static const _weekDays = AgendaCalendarBuilder.weekDayLabels;

  /// Respiro entre células.
  static const double _crossGap = 8.0;
  static const double _mainGap = 6.0;

  /// Margem interna: precisa começar depois das argolas (38) e terminar antes
  /// do corte dourado (13).
  static const EdgeInsets _inset = EdgeInsets.fromLTRB(58, 26, 34, 22);

  /// Altura MÍNIMA para compor o mês como PÁGINA (semanas dividindo a altura).
  /// Abaixo disto as células ficariam ilegíveis e o número do dia vazaria:
  /// a página passa a usar linhas naturais de 96px e rola com o corpo.
  ///
  /// 560 = cabeçalho (~140) + rodapé (~40) + 6 semanas de ~62px de corpo.
  static const double _minPageHeight = 560.0;

  @override
  Widget build(BuildContext context) {
    final pageHeight = height != null && height! >= _minPageHeight
        ? height
        : null;
    final board = AgendaNotebookSheet(
      key: const Key('agenda_month_view'),
      radius: 6,
      padding: _inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          const SizedBox(height: 12),
          _goldRule(),
          const SizedBox(height: 12),
          _weekHeader(),
          const SizedBox(height: 7),
          if (pageHeight != null)
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => _grid(
                  constraints.maxWidth,
                  constraints.maxHeight,
                  shrinkWrap: false,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) =>
                  _grid(constraints.maxWidth, null, shrinkWrap: true),
            ),
          _footer(),
        ],
      ),
    );

    if (pageHeight == null) return board;
    return SizedBox(height: pageHeight, child: board);
  }

  // ---------------------------------------------------------------------------
  // CABEÇALHO — overline dourada, mês em serif grande, navegação e "Hoje".
  // ---------------------------------------------------------------------------
  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              'MÊS',
              style: AgendaProTokens.typoOverline.copyWith(
                color: AgendaProTokens.primaryAction,
                letterSpacing: 3.6,
              ),
            ),
            const Spacer(),
            if (scopeControls != null)
              Flexible(
                child: ExcludeSemantics(
                  child: MediaQuery.withNoTextScaling(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: scopeControls!,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RichText(
                      key: const Key('agenda_month_title'),
                      maxLines: 1,
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: _monthName(month),
                            style: const TextStyle(
                              fontFamily: 'Playfair Display',
                              fontSize: 42,
                              height: 1.0,
                              fontWeight: FontWeight.w400,
                              letterSpacing: -0.4,
                              color: AgendaProTokens.textPrimary,
                            ),
                          ),
                          TextSpan(
                            text: '  ${month.year}',
                            style: TextStyle(
                              fontFamily: 'Playfair Display',
                              fontSize: 22,
                              height: 1.0,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0.6,
                              fontFeatures: const [FontFeature.liningFigures()],
                              color: AgendaProTokens.primaryAction.withValues(
                                alpha: 0.9,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  // Resumo REAL do mês (sem número inventado): é o subtítulo da
                  // página, no lugar da faixa vazia que havia sob o título.
                  Text(
                    _summary(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0.2,
                      color: AgendaProTokens.textMuted.withValues(alpha: 0.95),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _navButton(
                    key: const Key('agenda_month_previous'),
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Mês anterior',
                    onPressed: onPreviousMonth,
                  ),
                  const SizedBox(width: 4),
                  _todayKey(),
                  const SizedBox(width: 4),
                  _navButton(
                    key: const Key('agenda_month_next'),
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Próximo mês',
                    onPressed: onNextMonth,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _navButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AgendaProTokens.primaryAction.withValues(alpha: 0.28),
            ),
          ),
          child: Icon(icon, size: 18, color: AgendaProTokens.textSecondary),
        ),
      ),
    );
  }

  /// "Hoje" — a MESMA assinatura manuscrita dourada da folha do dia.
  Widget _todayKey() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('agenda_month_today'),
        onTap: onToday,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Text(
            'Hoje',
            style: TextStyle(
              fontFamily: 'Great Vibes',
              fontSize: 23,
              height: 1.0,
              color: AgendaProTokens.primaryAction,
              shadows: [
                Shadow(
                  color: AgendaProTokens.primaryAction.withValues(alpha: 0.30),
                  blurRadius: 9,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Filete dourado que separa o cabeçalho da grade (some para a direita).
  Widget _goldRule() {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AgendaProTokens.primaryAction.withValues(alpha: 0.50),
            AgendaProTokens.primaryAction.withValues(alpha: 0.14),
            AgendaProTokens.primaryAction.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
    );
  }

  Widget _weekHeader() {
    return Row(
      children: [
        for (var i = 0; i < _weekDays.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Text(
                _weekDays[i],
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.9,
                  // Fim de semana em ouro queimado: o calendário marca a
                  // diferença sem precisar de caixa ou cor de fundo.
                  color: i == 0 || i == 6
                      ? AgendaProTokens.primaryAction.withValues(alpha: 0.62)
                      : AgendaProTokens.textMuted.withValues(alpha: 0.95),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // GRADE
  // ---------------------------------------------------------------------------
  Widget _grid(
    double width,
    double? availableHeight, {
    required bool shrinkWrap,
  }) {
    final gridStart = AgendaCalendarBuilder.gridStartFor(month);
    final cells = _buildMonthCells(gridStart);
    final rows = (cells.length / 7).ceil();

    Widget rowOf(int row) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var col = 0; col < 7; col++) ...[
            if (col > 0) const SizedBox(width: _crossGap),
            Expanded(
              child: row * 7 + col < cells.length
                  ? cells[row * 7 + col]
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      );
    }

    // Composição NATURAL (harness / altura indefinida): linhas de altura fixa.
    if (shrinkWrap || availableHeight == null || !availableHeight.isFinite) {
      return Column(
        key: const Key('agenda_month_grid'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var row = 0; row < rows; row++) ...[
            if (row > 0) const SizedBox(height: _mainGap),
            SizedBox(height: 96, child: rowOf(row)),
          ],
        ],
      );
    }

    // Composição na PÁGINA: as linhas DIVIDEM a altura disponível (Expanded).
    // Sem aritmética de altura de célula — a última semana nunca é cortada e a
    // área do painel é sempre preenchida.
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: width,
        child: Column(
          key: const Key('agenda_month_grid'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var row = 0; row < rows; row++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: row == 0 ? 0 : _mainGap),
                  child: rowOf(row),
                ),
              ),
          ],
        ),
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
    final today = _sameDay(day, DateTime.now());
    final weekend = day.weekday == DateTime.saturday ||
        day.weekday == DateTime.sunday;
    final items = occupancies
        .where(
          (o) =>
              o.start.isBefore(day.add(const Duration(days: 1))) &&
              o.end.isAfter(day),
        )
        .toList(growable: false)
      ..sort((a, b) => a.start.compareTo(b.start));
    final hasConflict = inMonth && _hasConflict(items);

    final radius = BorderRadius.circular(7);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: selected
            // Banho quente MUITO discreto: o dourado do dia ativo é o filete
            // e o número, não um bloco de ouro.
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2A2110), Color(0xFF14100A)],
              )
            : inMonth
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: weekend
                    // Fim de semana levemente mais fundo: a semana ganha
                    // ritmo sem precisar de linhas desenhadas.
                    ? const [Color(0xFF0A0A0C), Color(0xFF070709)]
                    : const [Color(0x0AFFFFFF), Color(0x00FFFFFF)],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0x00000000), Color(0x00000000)],
              ),
        border: Border.all(
          color: selected
              ? AgendaProTokens.primaryAction.withValues(alpha: 0.90)
              : inMonth
              ? const Color(0x14FFFFFF)
              : const Color(0x00000000),
          width: selected ? 1.3 : 1.0,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AgendaProTokens.primaryAction.withValues(alpha: 0.10),
                  blurRadius: 16,
                  spreadRadius: -4,
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('agenda_month_day_${_dateKey(day)}'),
          // §9 — dias de meses vizinhos também navegam: selecionam a data e o
          // calendário passa para o mês daquele dia.
          onTap: () => onSelectDay(day),
          hoverColor: AgendaProTokens.primaryAction.withValues(alpha: 0.05),
          highlightColor: Colors.transparent,
          splashColor: AgendaProTokens.primaryAction.withValues(alpha: 0.04),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // O conteúdo vive DENTRO do recuo: o orçamento dos chips
              // desconta esse padding. Células muito baixas reduzem o próprio
              // recuo — o número do dia nunca é cortado.
              final vPad = constraints.maxHeight < 40 ? 3.0 : 8.0;
              final body = constraints.maxHeight - vPad * 2;
              // Célula baixa demais para chips: cai para os LEDs semânticos.
              final showChips = inMonth && items.isNotEmpty && body >= 52;
              final showLeds = inMonth && items.isNotEmpty && body >= 30;
              // Número do dia (~24px) + N chips (~18px cada) + linha "+N"
              // (~9px). A quantidade é derivada da ALTURA REAL da célula.
              final maxChips = body >= 90
                  ? 3
                  : body >= 72
                  ? 2
                  : 1;

              // RECUO HORIZONTAL RESPONSIVO: numa célula de ~57px (mês no
              // celular) os 10px de cada lado comiam quase toda a largura e o
              // numeral estourava a linha. O recuo cede antes do conteúdo.
              final hPad = constraints.maxWidth < 78 ? 3.0 : 10.0;
              return Padding(
                padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, vPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _dayNumber(
                              day,
                              selected: selected,
                              today: today,
                              inMonth: inMonth,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (hasConflict)
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AgendaProTokens.primaryAction.withValues(
                                alpha: 0.9,
                              ),
                              shape: BoxShape.circle,
                              boxShadow: AgendaProTokens.ledEmissionSubtle(
                                AgendaProTokens.primaryAction,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    if (showChips) _chips(items, maxChips),
                    if (showLeds) _leds(items),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Número do dia — SERIFADO, como a data da folha. O dia de HOJE ganha um
  /// aro dourado fino (o mesmo gesto do marcador da lombada).
  Widget _dayNumber(
    DateTime day, {
    required bool selected,
    required bool today,
    required bool inMonth,
  }) {
    final number = Text(
      '${day.day}',
      style: TextStyle(
        fontFamily: 'Playfair Display',
        fontSize: selected || today ? 21 : 20,
        height: 1.0,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        // Figuras lineares: o número do dia tem de ter a altura de uma data,
        // não de um algarismo oldstyle.
        fontFeatures: const [FontFeature.liningFigures()],
        color: selected
            ? AgendaProTokens.primaryAction
            : today
            ? AgendaProTokens.primaryAction.withValues(alpha: 0.95)
            : inMonth
            ? AgendaProTokens.textPrimary.withValues(alpha: 0.94)
            : AgendaProTokens.textMuted.withValues(alpha: 0.34),
      ),
    );

    if (!today) return number;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
        border: Border.all(
          color: AgendaProTokens.primaryAction.withValues(
            alpha: selected ? 0.75 : 0.45,
          ),
        ),
      ),
      child: number,
    );
  }

  /// Chips dos compromissos do dia: LED semântico + horário + título.
  Widget _chips(List<AgendaOccupancy> items, int maxChips) {
    final shown = items.take(maxChips).toList(growable: false);
    final hidden = items.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
              decoration: BoxDecoration(
                color: item.kind.color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(3),
                border: Border(
                  left: BorderSide(
                    color: item.kind.color.withValues(alpha: 0.85),
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      _time(item.start),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: 9,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                        color: item.kind.color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        height: 1.1,
                        color: AgendaProTokens.textSecondary.withValues(
                          alpha: 0.92,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (hidden > 0)
          Text(
            '+$hidden',
            style: TextStyle(
              fontSize: 8.5,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: AgendaProTokens.textMuted.withValues(alpha: 0.85),
            ),
          ),
      ],
    );
  }

  /// Fallback para células baixas: LEDs semânticos.
  Widget _leds(List<AgendaOccupancy> items) {
    return SizedBox(
      height: 6,
      child: Row(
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
                boxShadow: AgendaProTokens.ledEmission(items[i].kind.color),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // RODAPÉ — o resumo real do mês. Fecha a página em vez de deixá-la solta.
  // ---------------------------------------------------------------------------
  Widget _footer() {
    final (:events, :days) = _monthStats();
    final total = events;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(child: _footerRule()),
          const SizedBox(width: 12),
          // O resumo é longo ("NENHUM COMPROMISSO EM AGOSTO"): em celular ele
          // precisa ceder/quebrar em vez de empurrar as réguas e estourar.
          Flexible(
            child: Text(
              _footerLabel(total, days),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.2,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.9,
                color: AgendaProTokens.textMuted.withValues(alpha: 0.9),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: _footerRule()),
        ],
      ),
    );
  }

  Widget _footerRule() {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AgendaProTokens.primaryAction.withValues(alpha: 0.0),
            AgendaProTokens.primaryAction.withValues(alpha: 0.30),
          ],
        ),
      ),
    );
  }

  String _footerLabel(int total, int days) {
    if (total == 0) return 'NENHUM COMPROMISSO EM ${_monthName(month).toUpperCase()}';
    final events = total == 1 ? '1 COMPROMISSO' : '$total COMPROMISSOS';
    final dayLabel = days == 1 ? '1 DIA COM AGENDA' : '$days DIAS COM AGENDA';
    return '$events  •  $dayLabel';
  }

  /// Estatística REAL do mês: cada compromisso conta uma vez e cada dia
  /// coberto (inclusive os de um compromisso que atravessa a meia-noite)
  /// conta uma vez. Título e rodapé leem daqui — nunca de contas paralelas,
  /// que foi o que fez o resumo dizer "6 dias" e o rodapé "8 dias".
  ({int events, int days}) _monthStats() {
    var events = 0;
    final days = <String>{};
    for (final item in occupancies) {
      var cursor = DateTime(item.start.year, item.start.month, item.start.day);
      final last = item.end.subtract(const Duration(minutes: 1));
      final end = DateTime(last.year, last.month, last.day);
      var inThisMonth = false;
      while (!cursor.isAfter(end)) {
        if (cursor.month == month.month && cursor.year == month.year) {
          inThisMonth = true;
          days.add(_dateKey(cursor));
        }
        cursor = cursor.add(const Duration(days: 1));
      }
      if (inThisMonth) events += 1;
    }
    return (events: events, days: days.length);
  }

  String _summary() {
    final stats = _monthStats();
    if (stats.events == 0) {
      return 'Nenhum compromisso marcado neste mês';
    }
    final label = stats.days == 1
        ? 'Agenda em 1 dia do mês'
        : 'Agenda em ${stats.days} dias do mês';
    final conflicts = _monthConflictCount();
    if (conflicts == 0) return label;
    return '$label  •  ${conflicts == 1 ? '1 conflito' : '$conflicts conflitos'}';
  }

  /// Dias do mês com dois ou mais compromissos sobrepostos — o mesmo critério
  /// do ponto dourado das células.
  int _monthConflictCount() {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    var count = 0;
    for (var day = start;
        day.isBefore(end);
        day = day.add(const Duration(days: 1))) {
      final items = occupancies
          .where(
            (o) =>
                o.start.isBefore(day.add(const Duration(days: 1))) &&
                o.end.isAfter(day),
          )
          .toList(growable: false);
      if (items.length > 1 && _hasConflict(items)) count += 1;
    }
    return count;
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

  String _time(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)}';
  }

  String _monthName(DateTime date) {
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
    return months[date.month - 1];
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
