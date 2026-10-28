import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_calendar_builder.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// PRÓXIMOS EVENTOS — painel da coluna ESQUERDA, abaixo da AGENDA DO DIA
/// (recomposição da Agenda OPPER PRO: a área principal reúne os dois blocos e a
/// coluna direita fica com o CALENDÁRIO e o DJ PRO AI).
///
/// Lista SOMENTE os próximos compromissos recebidos por [events] (derivados
/// dos dados já carregados pela Agenda) em ordem cronológica. Não inventa
/// dados, não cria métricas e não consulta banco.
///
/// Os itens são CARDS COMPACTOS próprios (ver [_UpcomingEventRow]): 48px de
/// altura, medidos na referência vigente, para NÃO repetirem a altura dos cards
/// da AGENDA DO DIA. Quando o painel recebe mais altura do que a lista precisa,
/// os cards CRESCEM até [maxRowHeight] e o painel continua preenchido — nunca
/// sobra um vazio no rodapé da coluna esquerda. O toque abre o detalhe que já
/// existe ([onTapEvent]).
///
/// [limited] define a ALTURA do bloco na coluna esquerda:
///  • `true`  (coluna esquerda do desktop): o bloco é COMPACTO e LIMITADO a
///    [maxVisibleRows] cards — no máximo [threeCardsHeight]. Se houver mais
///    compromissos, a lista rola por dentro (nada é cortado) e o bloco NUNCA
///    cresce: a sobra de altura da coluna pertence à AGENDA DO DIA, que é o
///    bloco principal;
///  • `false` (composição empilhada/rolável): altura natural, com todos os
///    cards visíveis na página.
class AgendaUpcomingEventsCard extends StatelessWidget {
  const AgendaUpcomingEventsCard({
    super.key,
    required this.events,
    required this.onTapEvent,
    this.onViewAll,
    this.limited = false,
    this.height,
  });

  final List<AgendaOccupancy> events;
  final void Function(AgendaOccupancy occupancy) onTapEvent;

  /// "Ver todos →" — só é exibido quando o chamador fornece um destino que JÁ
  /// existe (o modo Lista da própria Agenda). Sem suporte, nada é mostrado.
  final VoidCallback? onViewAll;

  final bool limited;

  /// Altura EXATA do bloco na coluna de contexto. Quando informada, o painel
  /// PREENCHE essa área e calcula quantos cards inteiros cabem nela — o
  /// refinamento aprovado usa o espaço liberado pelo cartão de clima para
  /// mostrar mais compromissos SEM cortar nenhum card.
  final double? height;

  /// Altura do card compacto, MEDIDA na referência vigente
  /// (`Mockup da Agenda OPPER PRO.png`): a borda superior de cada card cai em
  /// y802, y856 e y910 — passo de 54px. O card tem 48px e o vão 6px.
  ///
  /// A medida anterior (58px) vinha da composição RE-BASELINE 5, em que o
  /// clima tinha apenas 136px e o painel absorvia quatro cards. Na MASTER
  /// vigente o painel tem ~207px e são TRÊS cards; com 58px só dois cabiam
  /// (defeito real de composição, corrigido aqui).
  static const double rowHeight = 48.0;

  /// Vão entre cards, MEDIDO na referência (802 → 856 → 910: passo 54px).
  static const double rowGap = 6.0;

  /// Cards COMPACTOS visíveis no bloco quando ele é limitado (a MASTER mostra
  /// três). Os demais ficam acessíveis rolando a lista por dentro. Com altura
  /// explícita ([height]) o número de cards é DERIVADO da área disponível —
  /// pode ser maior que três, nunca menor que um.
  static const int maxVisibleRows = 3;

  /// Altura do bloco com os TRÊS cards compactos da referência (chassi 52 +
  /// 3 × 48 + 2 × 6 = 208px). Com altura explícita o bloco cresce além dela.
  static const double threeCardsHeight =
      chromeHeight + maxVisibleRows * rowHeight + 2 * rowGap;

  /// Tudo o que o painel gasta FORA dos cards: recuo superior 10 + selo/
  /// cabeçalho 28 + vão do cabeçalho 4 + recuo inferior 10 = 52px. É a medida
  /// REAL do painel (conferida em widget test) — sem ela o cálculo de quantos
  /// cards inteiros cabem erra por 1px e "perde" um card.
  static const double chromeHeight = 52.0;

  /// Altura ocupada por [rows] cards inteiros, SEM o chassi do painel. É esta
  /// medida que garante que nenhum card apareça pela metade no rodapé.
  static double rowsHeight(int rows) =>
      rows <= 0 ? 0 : rows * rowHeight + (rows - 1) * rowGap;

  /// Quantos cards INTEIROS cabem num corpo de [bodyHeight] px. A tolerância
  /// de 0,5px absorve arredondamento sub-pixel do layout (sem ela um corpo de
  /// exatamente 190px "perdia" um card de 58+8).
  static int rowsThatFit(double bodyHeight) {
    if (!bodyHeight.isFinite || bodyHeight <= 0) return 1;
    final rows = ((bodyHeight + rowGap + 0.5) / (rowHeight + rowGap)).floor();
    return rows < 1 ? 1 : rows;
  }

  /// Altura EXATA do bloco para [events] compromissos: cresce em passos de um
  /// card compacto e PARA no teto de [maxVisibleRows] cards. É esta função que
  /// garante que PRÓXIMOS EVENTOS nunca dispute altura com a Agenda do Dia
  /// quando o chamador não informa uma altura própria.
  static double heightFor(int events) {
    final visible = events.clamp(0, maxVisibleRows);
    if (visible == 0) {
      // Sem eventos: cabeçalho + a linha discreta ("Nenhum evento futuro.").
      return chromeHeight + AgendaProTokens.spaceSm * 2 + 16.0;
    }
    // +1px de folga: a altura é derivada do conteúdo e um "encaixe exato"
    // deixaria o último card na fronteira do recorte.
    return chromeHeight + visible * rowHeight + (visible - 1) * rowGap + 1.0;
  }

  /// O bloco LIMITADO preenche a altura recebida; sem altura explícita mantém
  /// o teto de três cards da referência.
  BoxConstraints? get _constraints {
    if (!limited) return null;
    final explicit = height;
    if (explicit != null) return BoxConstraints.tightFor(height: explicit);
    return BoxConstraints.tightFor(height: heightFor(events.length));
  }

  @override
  Widget build(BuildContext context) {
    final list = events.isEmpty
        ? <Widget>[_empty()]
        : <Widget>[
            for (var index = 0; index < events.length; index++) ...[
              _UpcomingEventRow(
                key: Key('agenda_upcoming_item_${events[index].id}'),
                occupancy: events[index],
                onTap: () => onTapEvent(events[index]),
              ),
              if (index < events.length - 1)
                const SizedBox(height: rowGap),
            ],
          ];

    return Container(
      key: const Key('agenda_upcoming_events'),
      constraints: _constraints,
      decoration: BoxDecoration(
        // Mesmo corpo usinado da fascia (coesão com o painel do dia e com o
        // calendário).
        gradient: AgendaProTokens.brushedMetalSheen,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
        border: Border.all(color: AgendaProTokens.border),
        boxShadow: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(),
          // MASTER: o cabeçalho do bloco fica GRUDADO no primeiro card — o
          // respiro pertence ao corpo do painel, não entre título e lista.
          const SizedBox(height: AgendaProTokens.spaceXs),
          // No bloco LIMITADO (coluna de contexto) os cards são COMPACTOS e a
          // lista rola quando há mais compromissos do que cabem na área — o
          // recorte acontece SEMPRE na fronteira de um card inteiro.
          if (limited && events.isNotEmpty)
            Expanded(child: _limitedBody())
          else
            ...list,
        ],
      ),
    );
  }

  /// Corpo do bloco limitado: mostra tantos cards INTEIROS quantos a altura
  /// disponível permite e rola o restante. Nenhum card aparece pela metade no
  /// rodapé, porque a viewport é dimensionada em múltiplos do passo do card.
  Widget _limitedBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rows = rowsThatFit(constraints.maxHeight);
        final visible = events.take(rows).toList(growable: false);
        final fitsAll = events.length <= rows;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < visible.length; index++) ...[
              _UpcomingEventRow(
                key: Key('agenda_upcoming_item_${visible[index].id}'),
                occupancy: visible[index],
                onTap: () => onTapEvent(visible[index]),
              ),
              if (index < visible.length - 1) const SizedBox(height: rowGap),
            ],
          ],
        );

        if (fitsAll) return body;

        // Sobram compromissos: a viewport tem exatamente a altura dos cards
        // inteiros e a rolagem leva aos demais (com a barra discreta).
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: rowsHeight(visible.length),
            child: Scrollbar(
              thickness: 3,
              radius: const Radius.circular(2),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (var index = 0; index < events.length; index++) ...[
                    _UpcomingEventRow(
                      key: Key('agenda_upcoming_item_${events[index].id}'),
                      occupancy: events[index],
                      onTap: () => onTapEvent(events[index]),
                    ),
                    if (index < events.length - 1)
                      const SizedBox(height: rowGap),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    return Row(
      children: [
        // MASTER: cada painel abre com o selo dourado e o título ao lado — o
        // MESMO cabeçalho do painel AGENDA DO DIA (linguagem de painel).
        AgendaProTokens.panelGlyph(Icons.update),
        const SizedBox(width: 14),
        // O título ocupa a folga da linha (empurra a ação para a direita).
        // Quando a coluna é estreita, ele REDUZ de corpo (FittedBox
        // scaleDown) em vez de truncar: o nome do painel é rótulo de
        // referência e deve ser lido inteiro em qualquer largura.
        const Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'PRÓXIMOS EVENTOS',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AgendaProTokens.primaryAction,
                  letterSpacing: 2.4,
                ),
              ),
            ),
          ),
        ),
        // "Ver todos →" somente quando existe destino JÁ suportado (modo
        // Lista da Agenda). Nunca um fluxo novo criado só para o link.
        if (onViewAll != null)
          TextButton(
            key: const Key('agenda_upcoming_view_all'),
            onPressed: onViewAll,
            style: TextButton.styleFrom(
              foregroundColor: AgendaProTokens.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // MASTER: a linha de título é CURTA (o bloco precisa dos 3 cards).
              minimumSize: const Size(0, 24),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Ver todos →',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _empty() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AgendaProTokens.spaceSm),
      child: Text(
        'Nenhum evento futuro.',
        key: const Key('agenda_upcoming_empty'),
        style: TextStyle(fontSize: 12, color: AgendaProTokens.textMuted),
      ),
    );
  }
}

/// Card COMPACTO de um próximo compromisso (~54px).
///
/// Anatomia medida na MASTER REFERENCE (`Mockup da Agenda OPPER PRO.png`):
///   • bloco de DATA à esquerda, empilhado em 3 linhas curtas
///     (mês / dia em destaque / dia da semana);
///   • divisor fino na cor semântica do compromisso (linguagem do card
///     oficial da Agenda do Dia);
///   • à direita: HORÁRIO (overline, cor semântica) → TÍTULO (protagonista)
///     → LOCAL (discreto);
///   • chevron discreto na extremidade direita (a linha é clicável).
class _UpcomingEventRow extends StatefulWidget {
  const _UpcomingEventRow({
    super.key,
    required this.occupancy,
    required this.onTap,
  });

  final AgendaOccupancy occupancy;
  final VoidCallback onTap;

  @override
  State<_UpcomingEventRow> createState() => _UpcomingEventRowState();
}

class _UpcomingEventRowState extends State<_UpcomingEventRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final occupancy = widget.occupancy;
    final kindColor = occupancy.kind.color;

    return SizedBox(
      height: AgendaUpcomingEventsCard.rowHeight,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: AgendaProTokens.microInteractionDuration,
          curve: AgendaProTokens.microInteractionCurve,
          decoration: BoxDecoration(
            // Mesma superfície de módulo usinado do card oficial.
            color: _hovered
                ? AgendaProTokens.surfaceVariant
                : AgendaProTokens.surface,
            borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
            border: Border.all(
              color: _hovered
                  ? AgendaProTokens.chassisTopEdge
                  : AgendaProTokens.border,
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              hoverColor: Colors.transparent,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    _dateStack(occupancy.start),
                    _divider(kindColor),
                    Expanded(child: _content(occupancy, kindColor)),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AgendaProTokens.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Data empilhada: mês / DIA / dia da semana (3 linhas curtas, MASTER —
  /// o número do dia é o maior corpo do card, tinta de ~20-25px).
  Widget _dateStack(DateTime date) {
    // `height: 1.0` explícito ALÉM do strut: o bloco de data tem altura
    // determinística mesmo quando a fonte resolvida é a de fallback (o card
    // compacto não pode depender das métricas de uma fonte específica).
    const muted = TextStyle(
      fontSize: 9.5,
      height: 1.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
      color: AgendaProTokens.textMuted,
    );
    return SizedBox(
      width: 40,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            AgendaCalendarBuilder.monthShortLabels[date.month - 1]
                .toUpperCase(),
            // maxLines/softWrap explícitos: o bloco de data tem altura
            // DETERMINÍSTICA em qualquer fonte (inclusive a de fallback, que é
            // mais larga) — o card compacto não pode quebrar linha aqui.
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: muted,
            strutStyle: _strut(9.5),
          ),
          Text(
            '${date.day}',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: const TextStyle(
              fontSize: 21,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: AgendaProTokens.textPrimary,
            ),
            strutStyle: _strut(21),
          ),
          Text(
            AgendaCalendarBuilder.weekDayLabels[date.weekday % 7].toUpperCase(),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: muted,
            strutStyle: _strut(9.5),
          ),
        ],
      ),
    );
  }

  Widget _divider(Color color) {
    return Container(
      width: 2,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
      ),
    );
  }

  /// Linha de altura DETERMINÍSTICA (independe das métricas da fonte), para o
  /// card compacto manter as 3 linhas exatamente dentro dos 54px da MASTER.
  StrutStyle _strut(double fontSize) => StrutStyle(
    fontSize: fontSize,
    height: 1.0,
    forceStrutHeight: true,
  );

  Widget _content(AgendaOccupancy occupancy, Color kindColor) {
    final local = _localText(occupancy);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // HORÁRIO — overline discreto na cor semântica do compromisso.
        Text(
          '${_time(occupancy.start)} – ${_time(occupancy.end)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          strutStyle: _strut(10.5),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: kindColor,
          ),
        ),
        const SizedBox(height: 3),
        // TÍTULO — protagonista do card (MASTER: tinta de ~15px).
        Text(
          occupancy.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          strutStyle: _strut(15),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AgendaProTokens.textPrimary,
          ),
        ),
        // LOCAL — discreto; some quando não há informação.
        if (local != null) ...[
          const SizedBox(height: 2),
          Text(
            local,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            strutStyle: _strut(12),
            style: const TextStyle(
              fontSize: 12,
              color: AgendaProTokens.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  String _time(DateTime value) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)}';
  }

  String? _localText(AgendaOccupancy occupancy) {
    final venue = occupancy.venue?.trim();
    final address = occupancy.localAddress?.trim();
    final parts = <String>[
      if (venue != null && venue.isNotEmpty) venue,
      if (address != null && address.isNotEmpty) address,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}
