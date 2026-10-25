import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import 'agenda_occupancy_list_item.dart';

/// Um bloco de evento POSICIONADO na folha do dia.
class AgendaDaySheetBlock {
  const AgendaDaySheetBlock({
    required this.occupancy,
    required this.top,
    required this.height,
    required this.lane,
    required this.laneCount,
  });

  final AgendaOccupancy occupancy;

  /// Deslocamento vertical (px) dentro da folha.
  final double top;
  final double height;

  /// Faixa horizontal: compromissos que se SOBREPÕEM ficam lado a lado, cada
  /// um na sua lane — nenhum horário é "empurrado" para mentir sobre o início.
  final int lane;

  /// Quantas lanes o grupo de sobreposição tem (define a largura do bloco).
  final int laneCount;
}

/// Geometria PURA da folha do dia (sem widgets): converte horários em
/// coordenadas verticais e resolve sobreposição em lanes.
class AgendaDaySheetLayout {
  const AgendaDaySheetLayout({
    required this.firstHour,
    required this.lastHour,
    required this.pixelsPerMinute,
    required this.blocks,
    required this.totalHeight,
    required this.scrolls,
    required this.nowOffset,
  });

  final int firstHour;
  final int lastHour;
  final double pixelsPerMinute;
  final List<AgendaDaySheetBlock> blocks;

  /// Altura total da folha. Quando [scrolls] é falso, é EXATAMENTE a altura
  /// disponível (a grade preenche o painel: nada de vazio).
  final double totalHeight;
  final bool scrolls;

  /// Posição (px) da linha AGORA — apenas quando o dia exibido é hoje.
  final double? nowOffset;

  double offsetForMinutes(int minutes) =>
      (minutes - firstHour * 60) * pixelsPerMinute;

  /// Monta a folha para [items] no dia [day], ocupando [availableHeight].
  ///
  /// 1. A JANELA é o dia de operação (08:00 → 22:00) da referência; um
  ///    compromisso fora dela expande a janela (com 1h de respiro).
  /// 2. A ESCALA é calculada para PREENCHER a altura disponível — é isso que
  ///    faz a folha parecer uma agenda mesmo com 0 ou 1 compromisso.
  /// 3. Sobreposição vira LANE (lado a lado); dentro da mesma lane, blocos
  ///    curtos com altura mínima não invadem o próximo.
  /// 4. Se a escala ficar abaixo do legível, a folha ROLA (nada é cortado).
  static AgendaDaySheetLayout compute({
    required List<AgendaOccupancy> items,
    required DateTime day,
    required double availableHeight,
    DateTime? now,
    double minBlockHeight = AgendaDaySheet.minBlockHeight,
  }) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    // A geometria é pública e PURA: ela mesma ordena (cronológica, com
    // desempate por id) — o mesmo critério da Agenda do Dia. Assim a folha
    // nunca depende de quem a chama ter ordenado antes.
    final ordered = [...items]
      ..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });

    final window = _window(items: ordered, dayStart: dayStart, dayEnd: dayEnd);
    final firstHour = window.first;
    final lastHour = window.last;
    final spanMinutes = ((lastHour - firstHour) * 60).toDouble();

    // Passada 1 — PREENCHER: a grade ocupa exatamente a altura disponível.
    final fitPixelsPerMinute = availableHeight.isFinite && availableHeight > 0
        ? availableHeight / spanMinutes
        : AgendaDaySheet.fallbackPixelsPerMinute;

    var packed = _pack(
      items: ordered,
      dayStart: dayStart,
      dayEnd: dayEnd,
      firstHour: firstHour,
      pixelsPerMinute: fitPixelsPerMinute,
      minBlockHeight: minBlockHeight,
      maxBottom: spanMinutes * fitPixelsPerMinute,
    );

    // Altura mínima ADAPTATIVA: enquanto a folha tiver sobra, os blocos CURTOS
    // crescem até caber a hierarquia completa (título + local + anotação) —
    // um compromisso de 1h num dia tranquilo não esconde informação. Em dia
    // cheio, os blocos ficam no mínimo legível para caber tudo.
    var minBlock = minBlockHeight;
    if (availableHeight.isFinite && availableHeight > 0) {
      for (var attempt = 0; attempt < 6; attempt++) {
        if (packed.bottom > availableHeight + 0.5) break;
        final slack = availableHeight - packed.bottom;
        if (slack < 4) break;
        final growable = packed.blocks
            .where((b) => b.height < AgendaDaySheet.maxBlockHeight)
            .length;
        if (growable == 0) break;
        final next = math.min(
          minBlock + slack / growable,
          AgendaDaySheet.maxBlockHeight,
        );
        if (next <= minBlock + 0.5) break;
        minBlock = next;
        packed = _pack(
          items: ordered,
          dayStart: dayStart,
          dayEnd: dayEnd,
          firstHour: firstHour,
          pixelsPerMinute: fitPixelsPerMinute,
          minBlockHeight: minBlock,
          maxBottom: spanMinutes * fitPixelsPerMinute,
        );
      }
    }

    // A RÉGUA tem fim: um compromisso que termina à meia-noite termina NO FIM
    // da folha — nunca alguns pixels abaixo dela. O ajuste é feito no
    // empacotamento, sobre a sobra da ALTURA MÍNIMA; o topo (horário real)
    // fica intacto e conteúdo que realmente não cabe continua rolando.

    // A folha NÃO rola se: (a) a escala ainda é legível e (b) os blocos —
    // já com a altura mínima e o empilhamento por lane — cabem na altura.
    final fits =
        availableHeight.isFinite &&
        availableHeight > 0 &&
        fitPixelsPerMinute >= AgendaDaySheet.minPixelsPerMinute &&
        packed.bottom <= availableHeight + 0.5;

    if (fits) {
      return AgendaDaySheetLayout(
        firstHour: firstHour,
        lastHour: lastHour,
        pixelsPerMinute: fitPixelsPerMinute,
        blocks: packed.blocks,
        totalHeight: availableHeight,
        scrolls: false,
        nowOffset: _nowOffset(
          now: now,
          dayStart: dayStart,
          dayEnd: dayEnd,
          firstHour: firstHour,
          pixelsPerMinute: fitPixelsPerMinute,
        ),
      );
    }

    // Passada 2 — ROLAGEM: não cabe tudo; a folha cresce e rola por dentro.
    const scrollPixelsPerMinute = AgendaDaySheet.scrollPixelsPerMinute;
    packed = _pack(
      items: ordered,
      dayStart: dayStart,
      dayEnd: dayEnd,
      firstHour: firstHour,
      pixelsPerMinute: scrollPixelsPerMinute,
      minBlockHeight: minBlockHeight,
    );    return AgendaDaySheetLayout(
      firstHour: firstHour,
      lastHour: lastHour,
      pixelsPerMinute: scrollPixelsPerMinute,
      blocks: packed.blocks,
      totalHeight: math.max(
        spanMinutes * scrollPixelsPerMinute,
        packed.bottom,
      ),
      scrolls: true,
      nowOffset: _nowOffset(
        now: now,
        dayStart: dayStart,
        dayEnd: dayEnd,
        firstHour: firstHour,
        pixelsPerMinute: scrollPixelsPerMinute,
      ),
    );
  }

  /// JANELA de horas: sempre o dia de operação (08:00 → 22:00) da referência.
  /// Um compromisso fora dessa faixa EXPANDE a janela com 1h de respiro; um
  /// compromisso dentro dela não encolhe a régua (a folha continua cheia).
  static ({int first, int last}) _window({
    required List<AgendaOccupancy> items,
    required DateTime dayStart,
    required DateTime dayEnd,
  }) {
    if (items.isEmpty) {
      return (
        first: AgendaDaySheet.baseFirstHour,
        last: AgendaDaySheet.baseLastHour,
      );
    }
    var minStart = 24 * 60;
    var maxEnd = 0;
    for (final item in items) {
      minStart = math.min(
        minStart,
        _minutesSinceDayStart(item.start, dayStart, dayEnd),
      );
      maxEnd = math.max(
        maxEnd,
        _minutesSinceDayStart(item.end, dayStart, dayEnd),
      );
    }
    var first = math.min(AgendaDaySheet.baseFirstHour, (minStart ~/ 60) - 1);
    var last = math.max(AgendaDaySheet.baseLastHour, (maxEnd / 60).ceil() + 1);
    final span = last - first;
    if (span < AgendaDaySheet.minWindowHours) {
      final missing = AgendaDaySheet.minWindowHours - span;
      first -= missing ~/ 2;
      last += missing - missing ~/ 2;
    }
    final firstHour = first.clamp(0, 23);
    return (first: firstHour, last: last.clamp(firstHour + 1, 24));
  }

  /// Posiciona os blocos: lanes para sobreposição + empilhamento por lane.
  static _PackedLayout _pack({
    required List<AgendaOccupancy> items,
    required DateTime dayStart,
    required DateTime dayEnd,
    required int firstHour,
    required double pixelsPerMinute,
    required double minBlockHeight,
    double? maxBottom,
  }) {
    if (items.isEmpty) {
      return const _PackedLayout(blocks: [], bottom: 0);
    }

    final starts = [
      for (final item in items)
        _minutesSinceDayStart(item.start, dayStart, dayEnd),
    ];
    final ends = [
      for (final item in items)
        _minutesSinceDayStart(item.end, dayStart, dayEnd),
    ];

    // 1) CLUSTERS de sobreposição transitiva: só quem realmente se cruza
    // divide largura. Um dia com dois eventos no mesmo horário e outros seis
    // espalhados NÃO deixa a folha inteira estreita.
    final laneOf = List<int>.filled(items.length, 0);
    final lanesPerCluster = <int, int>{};
    var index = 0;
    while (index < items.length) {
      var clusterEnd = ends[index];
      var end = index;
      while (end + 1 < items.length && starts[end + 1] < clusterEnd) {
        end++;
        clusterEnd = math.max(clusterEnd, ends[end]);
      }
      final lanes = <List<int>>[]; // fim (min) de cada lane ocupada
      for (var i = index; i <= end; i++) {
        var placed = false;
        for (var lane = 0; lane < lanes.length; lane++) {
          if (lanes[lane].last <= starts[i]) {
            lanes[lane].add(ends[i]);
            laneOf[i] = lane;
            placed = true;
            break;
          }
        }
        if (!placed) {
          lanes.add([ends[i]]);
          laneOf[i] = lanes.length - 1;
        }
      }
      for (var i = index; i <= end; i++) {
        lanesPerCluster[i] = lanes.length;
      }
      index = end + 1;
    }

    // 2) POSIÇÃO vertical: topo pelo horário real; altura mínima legível; e,
    // na MESMA lane, o bloco seguinte nunca invade o anterior.
    final blocks = <AgendaDaySheetBlock>[];
    final laneCursor = <int, double>{};
    for (var i = 0; i < items.length; i++) {
      final lane = laneOf[i];
      final rawTop = (starts[i] - firstHour * 60) * pixelsPerMinute;
      var top = math.max(rawTop, 0.0);
      final cursor = laneCursor[lane];
      // Só empurra quando o bloco anterior REALMENTE invade este horário. Um
      // bloco que começa depois do fim do anterior mantém o topo no horário
      // exato — o início real nunca é deslocado para abrir um vão decorativo.
      if (cursor != null && top < cursor) {
        top = cursor + AgendaDaySheet.blockGap;
      }
      final rawHeight = math.max(ends[i] - starts[i], 15) * pixelsPerMinute;
      var height = math.max(rawHeight, minBlockHeight);
      // A régua tem fim: a sobra da altura mínima na última faixa é cortada
      // no fim da folha (o topo — horário real — nunca muda).
      if (maxBottom != null && top + height > maxBottom) {
        height = math.max(maxBottom - top, 0);
      }
      if (height <= 0.5) {
        laneCursor[lane] = top;
        continue;
      }
      blocks.add(
        AgendaDaySheetBlock(
          occupancy: items[i],
          top: top,
          height: height,
          lane: lane,
          laneCount: lanesPerCluster[i] ?? 1,
        ),
      );
      laneCursor[lane] = top + height;
    }

    var bottom = 0.0;
    for (final block in blocks) {
      bottom = math.max(bottom, block.top + block.height);
    }
    return _PackedLayout(blocks: blocks, bottom: bottom);
  }

  /// Minutos desde a meia-noite do dia exibido, com clamp em [0, 1440]
  /// (compromissos que cruzam a meia-noite terminam no fim da folha).
  static int _minutesSinceDayStart(
    DateTime value,
    DateTime dayStart,
    DateTime dayEnd,
  ) {
    if (!value.isAfter(dayStart)) {
      return 0;
    }
    if (!value.isBefore(dayEnd)) {
      return 1440;
    }
    return value.hour * 60 + value.minute;
  }

  static double? _nowOffset({
    required DateTime? now,
    required DateTime dayStart,
    required DateTime dayEnd,
    required int firstHour,
    required double pixelsPerMinute,
  }) {
    if (now == null) {
      return null;
    }
    if (now.isBefore(dayStart) || !now.isBefore(dayEnd)) {
      return null;
    }
    final offset =
        (now.hour * 60 + now.minute - firstHour * 60) * pixelsPerMinute;
    return offset < 0 ? null : offset;
  }
}

class _PackedLayout {
  const _PackedLayout({required this.blocks, required this.bottom});

  final List<AgendaDaySheetBlock> blocks;
  final double bottom;
}

/// AGENDA DO DIA como FOLHA DE AGENDA DIGITAL (dark, premium, técnica).
///
/// Não é papel, não é planilha e não é um calendário genérico: é uma FOLHA
/// OPERACIONAL — régua de horas extremamente discreta à esquerda, linhas
/// hairline, e os compromissos como módulos posicionados na faixa do seu
/// horário. O dourado aparece só onde é estado (CONFLITO/AGORA).
///
/// Com ZERO compromissos a folha continua sendo uma folha: a grade horária
/// preenche o painel e uma linha discreta avisa que o dia está livre. É o que
/// evita o "card grande e vazio" com poucos eventos.
class AgendaDaySheet extends StatelessWidget {
  const AgendaDaySheet({
    super.key,
    required this.day,
    required this.items,
    required this.conflictIds,
    required this.onTapEvent,
    this.now,
    this.emptyAction,
  });

  final DateTime day;
  final List<AgendaOccupancy> items;

  /// Ids (`occupancy.id`) que devem exibir a tag CONFLITO.
  final Set<String> conflictIds;

  final void Function(AgendaOccupancy occupancy) onTapEvent;

  /// Relógio da tela — desenha a linha AGORA quando o dia exibido é hoje.
  final DateTime? now;

  /// Ação oferecida quando o dia está livre (o botão já existe na Agenda).
  final Widget? emptyAction;

  /// Largura da régua de horas: os rótulos são alinhados à direita a 52px da
  /// margem da folha e as linhas começam em 78 (medido: x624 e x650 com a
  /// página em x510).
  static const double gutterWidth = 78.0;

  /// Respiro entre a régua e a coluna dos blocos (medido: cartões em x661).
  static const double blockInset = 11.0;

  /// Vão horizontal entre lanes de um mesmo grupo de sobreposição.
  static const double laneGap = 6.0;

  /// Janela base: o DIA DE OPERAÇÃO da referência aprovada (08:00 → 22:00).
  /// A folha mostra essa janela em qualquer dia, com ou sem compromissos — é
  /// a régua cheia que dá a leitura de agenda do mockup. Compromissos fora
  /// dela EXPANDEM a janela (1h de respiro em cada ponta); nunca a encolhem.
  static const int baseFirstHour = 8;

  /// A grade da referência vai até 24:00 (as linhas continuam depois das
  /// 22:00, quando os rótulos param) — é o que dá o passo de ~38px por hora
  /// em vez de esticar 14 horas pela página inteira.
  static const int baseLastHour = 24;

  /// Último rótulo impresso da régua (a referência imprime até 22:00).
  static const int lastLabelledHour = 22;

  /// Janela mínima (horas) quando o dia tem compromissos: garante régua
  /// espaçada mesmo com um único evento curto.
  static const int minWindowHours = 14;

  /// Altura mínima de um bloco para continuar legível.
  static const double minBlockHeight = 30.0;

  /// Teto do crescimento de um bloco quando a folha tem sobra: acima disto o
  /// bloco já mostra a hierarquia completa (título + local + anotação).
  static const double maxBlockHeight = 104.0;

  /// Vão entre blocos empilhados na MESMA lane.
  static const double blockGap = 3.0;

  /// Escala mínima aceita antes de a folha passar a ROLAR: abaixo disto as
  /// linhas de hora colam e a folha deixa de ser legível (~22px por hora).
  static const double minPixelsPerMinute = 22.0 / 60.0;

  /// Escala usada quando a folha precisa rolar (32px por hora).
  static const double scrollPixelsPerMinute = 32.0 / 60.0;

  static const double fallbackPixelsPerMinute = 30.0 / 60.0;

  /// Altura usada quando a folha é empilhada (telas estreitas / sem teto).
  static const double fallbackHeight = 460.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : fallbackHeight;
        final usableWidth = math.max(
          (constraints.maxWidth.isFinite ? constraints.maxWidth : double.infinity) -
              gutterWidth -
              blockInset,
          0.0,
        );
        final layout = AgendaDaySheetLayout.compute(
          items: items,
          day: day,
          availableHeight: available,
          now: now,
        );

        final sheet = SizedBox(
          key: const Key('agenda_occupancy_list'),
          height: layout.totalHeight,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // 1) GRADE — as horas são ESTRUTURA, não conteúdo: linhas
              // hairline e rótulos em cinza, sem competir com os eventos.
              // A linha e o rótulo são desenhados SEPARADOS: o rótulo da
              // última hora sobe para não ficar cortado no pé da folha,
              // enquanto a linha permanece exatamente na hora.
              for (
                var hour = layout.firstHour;
                hour <= layout.lastHour;
                hour++
              ) ...[
                _hourLine(layout, hour),
                _hourRule(layout, hour),
              ],
              // 2) LINHA AGORA — único dourado da folha além do CONFLITO.
              if (layout.nowOffset != null) _nowRule(layout.nowOffset!),
              // 3) COMPROMISSOS — módulos posicionados na faixa do horário,
              // na ordem cronológica do estado (a mesma da lista). Grupos que
              // se sobrepõem ficam LADO A LADO (lanes), nunca empilhados por
              // cima do horário uns dos outros.
              for (final block in layout.blocks)
                Positioned(
                  top: block.top,
                  left:
                      gutterWidth +
                      blockInset +
                      block.lane * (usableWidth / block.laneCount),
                  width:
                      usableWidth / block.laneCount -
                      (block.laneCount > 1 ? laneGap : 0),
                  height: block.height,
                  child: AgendaOccupancyListItem(
                    key: Key('agenda_occupancy_item_${block.occupancy.id}'),
                    occupancy: block.occupancy,
                    sheetHeight: block.height,
                    highlightConflict: conflictIds.contains(
                      block.occupancy.id,
                    ),
                    onTap: () => onTapEvent(block.occupancy),
                  ),
                ),
              // 4) DIA LIVRE — a folha não fica "vazia": a grade continua a
              // folha e uma linha discreta diz o que está acontecendo.
              if (items.isEmpty) _emptyOverlay(layout),
            ],
          ),
        );

        if (!layout.scrolls) {
          return sheet;
        }
        return Scrollbar(
          thickness: 3,
          radius: const Radius.circular(2),
          child: SingleChildScrollView(child: sheet),
        );
      },
    );
  }

  /// Rótulo da hora. A caixa (14px) é presa dentro da folha: na ÚLTIMA hora a
  /// caixa sobe o necessário para o texto não ser cortado no pé da folha — a
  /// linha da hora continua desenhada em [_hourLine], na posição exata.
  Widget _hourRule(AgendaDaySheetLayout layout, int hour) {
    final y = layout.offsetForMinutes(hour * 60);
    final labelHeight = 16.0;
    if (hour > lastLabelledHour) {
      // A régua continua, mas a referência imprime rótulos só até 22:00.
      return const SizedBox.shrink();
    }
    final top = math.min(
      y - labelHeight / 2,
      math.max(layout.totalHeight - labelHeight, 0.0),
    );
    return Positioned(
      key: Key('agenda_sheet_hour_$hour'),
      top: top,
      left: 0,
      width: gutterWidth - 26,
      height: labelHeight,
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          '${hour.toString().padLeft(2, '0')}:00',
          textAlign: TextAlign.right,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 13,
            height: 1.0,
            fontWeight: FontWeight.w400,
            color: AgendaProTokens.textMuted,
            letterSpacing: 0.2,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  /// Linha hairline da hora, sempre na posição EXATA do horário.
  Widget _hourLine(AgendaDaySheetLayout layout, int hour) {
    final y = layout.offsetForMinutes(hour * 60);
    return Positioned(
      top: y,
      left: gutterWidth,
      right: 0,
      height: 1,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AgendaProTokens.border.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }

  Widget _nowRule(double y) {
    return Positioned(
      key: const Key('agenda_sheet_now_rule'),
      top: y - 1,
      left: gutterWidth - 6,
      right: 0,
      height: 2,
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AgendaProTokens.primaryAction,
              boxShadow: AgendaProTokens.cardFaceShadow(),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              color: AgendaProTokens.primaryAction.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyOverlay(AgendaDaySheetLayout layout) {
    return Positioned(
      left: gutterWidth + blockInset,
      right: 0,
      top: layout.totalHeight * 0.34,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Overline discreta da folha: a frase completa do dia livre já vive
          // na linha de contagem acima do painel — a folha não a repete.
          Text(
            'DIA LIVRE',
            style: AgendaProTokens.typoWordmark.copyWith(
              color: AgendaProTokens.textMuted,
            ),
          ),
          if (emptyAction != null) ...[
            const SizedBox(height: 12),
            emptyAction!,
          ],
        ],
      ),
    );
  }
}
