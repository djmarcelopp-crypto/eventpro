import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_occupancy_presenter.dart';

/// AgendaPRO event card (PLAY 021 / BLOCO 2).
///
/// Reproduces the approved anatomy (Design Freeze Final — ESCOPO 2), left to
/// right: (a) indicador CIRCULAR de brilho sutil na cor semântica → (b) hora
/// em Inter tabular → (c) divisor vertical fino na cor semântica → (d) nome do
/// evento em branco/Inter → (e) local com pin oco em cinza → (f) tag
/// **CONFLITO** (borda dourada, sem preenchimento).
/// - Hover: elevação sutil do card. Sem banner externo.
///
/// Duas DENSIDADES, mesma anatomia e mesmas chaves:
///  • [sheetHeight] nulo   → card da lista (altura NATURAL, escala MASTER);
///  • [sheetHeight] não nulo → bloco da FOLHA DO DIA: ocupa exatamente a faixa
///    de horário reservada pela timeline e ADAPTA o conteúdo à altura (uma
///    linha em blocos curtos; título + local + anotação em blocos altos). Nada
///    é cortado nem esticado.
class AgendaOccupancyListItem extends StatefulWidget {
  const AgendaOccupancyListItem({
    super.key,
    required this.occupancy,
    required this.onTap,
    this.highlightConflict = false,
    this.sheetHeight,
  });

  final AgendaOccupancy occupancy;
  final VoidCallback onTap;

  /// True quando o compromisso sobrepõe outro no mesmo dia — exibe a tag
  /// **CONFLITO** em ouro (o freeze). Additive; padrão falso.
  final bool highlightConflict;

  /// Altura reservada para o bloco na FOLHA DO DIA (grade horária). `null`
  /// mantém o card na altura natural (lista/empilhamento).
  final double? sheetHeight;

  @override
  State<AgendaOccupancyListItem> createState() =>
      _AgendaOccupancyListItemState();
}

class _AgendaOccupancyListItemState extends State<AgendaOccupancyListItem> {
  bool _hovered = false;

  /// Bloco da folha: densidade controlada pela altura disponível.
  bool get _sheet => widget.sheetHeight != null;

  @override
  Widget build(BuildContext context) {
    final occupancy = widget.occupancy;
    final kindColor = occupancy.kind.color;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: AgendaProTokens.microInteractionDuration,
        curve: AgendaProTokens.microInteractionCurve,
        decoration: BoxDecoration(
          // Superfície limpa de módulo usinado (PREMIUM FINISH): corpo
          // #1E1E1E praticamente plano, borda hairline #2A2A2A, profundidade
          // SÓ na interação (nunca drop-shadow difuso).
          color: AgendaProTokens.surface,
          // Fillet de chassi (maquinado) em vez de canto arredondado de app.
          borderRadius: BorderRadius.circular(
            _sheet ? AgendaProTokens.radiusMachine + 2 : AgendaProTokens.radiusChassis,
          ),
          border: Border.all(
            color: _hovered
                ? AgendaProTokens.chassisTopEdge
                : AgendaProTokens.border,
            width: 1,
          ),
          boxShadow: _hovered
              ? AgendaProTokens.cardFaceHoverShadow()
              : AgendaProTokens.cardFaceShadow(),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Recompõe (recompose), nunca comprime: em larguras mínimas o
                // medidor de horário encolhe e o conteúdo ganha espaço; no
                // desktop mantém a anatomia da MASTER REFERENCE. O LED fecha
                // via Stack (Positioned), sem stretch — compatível com listas.
                final compact = constraints.maxWidth < 420;
                // Anatomia aprovada (ESCOPO 2): (a) indicador circular de brilho
                // sutil na cor semântica → (b) horário Inter tabular → (c)
                // divisor vertical fino na cor semântica → conteúdo.
                final ringColor = widget.highlightConflict
                    ? AgendaProTokens.primaryAction
                    : kindColor;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // (a) Indicador CIRCULAR com brilho — LED piloto semântico
                    // de 8px com glow (blur 6px, opacity 0.5) — MASTER REFERENCE.
                    Padding(
                      padding: EdgeInsets.only(
                        left: compact ? AgendaProTokens.spaceSm : 24,
                        top: _sheet
                            ? _sheetLedTop
                            : AgendaProTokens.spaceMd + 16,
                      ),
                      child: Container(
                        key: Key('agenda_item_led_${occupancy.kind.name}'),
                        width: AgendaProTokens.ledCardSize,
                        height: AgendaProTokens.ledCardSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ringColor,
                          boxShadow: AgendaProTokens.ledCardGlow(ringColor),
                        ),
                      ),
                    ),
                    // (b) Coluna do horário em Inter tabular.
                    _timeMeterColumn(occupancy, compact: compact),
                    // (c) Divisor vertical de 3px na cor semântica (MASTER).
                    Container(
                      width: AgendaProTokens.cardDividerWidth,
                      margin: EdgeInsets.symmetric(
                        vertical: _sheet
                            ? _sheetDividerMargin
                            : AgendaProTokens.spaceMd,
                      ),
                      decoration: BoxDecoration(
                        color: ringColor.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(
                          AgendaProTokens.radiusMachine,
                        ),
                        boxShadow: AgendaProTokens.ledCardGlow(ringColor),
                      ),
                    ),
                    // (d)(e)(f) Conteúdo: nome → local com pin → tag CONFLITO.
                    Expanded(
                      child: _contentColumn(occupancy, tight: compact),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // --- FOLHA DO DIA: recuos derivados da altura reservada ---------------
  static const double _sheetInset = 6.0;

  /// Recuo vertical do conteúdo do bloco: encolhe em blocos muito curtos para
  /// o conteúdo caber SEMPRE (nunca um overflow de 1px cortando a hierarquia).
  double get _sheetPadV {
    final h = widget.sheetHeight ?? 0;
    return h < 48 ? 4.0 : _sheetInset + 2;
  }

  double get _sheetLedTop =>
      _sheetInset + ((widget.sheetHeight ?? 0) >= 64 ? 6 : 2);

  double get _sheetDividerMargin =>
      _sheetInset + ((widget.sheetHeight ?? 0) >= 64 ? 4 : 0);

  /// Coluna do HORÁRIO (anat. aprovada) — QUIETO e tabular (PREMIUM FINISH):
  /// o NOME do evento é o protagonista; a hora é discreta, Inter tabular,
  /// peso leve, cor secundária. O estado vive no LED + divisor à esquerda.
  ///
  /// MASTER REFERENCE: sob o horário de início vive a linha "às HH:MM" (fim do
  /// compromisso) — a coluna do tempo é o medidor do card, com o início em
  /// corpo grande e o término em corpo menor, exatamente como na referência.
  Widget _timeMeterColumn(AgendaOccupancy occupancy, {bool compact = false}) {
    final h = widget.sheetHeight;
    // Em blocos curtos o "às HH:MM" não cabe: o MEDIDOR de início continua
    // (a anatomia e a leitura do horário nunca somem), o fim é omitido.
    final showEnd = !_sheet || h! >= 46;
    final timeSize = _sheet
        ? (h! < 72 ? 13.0 : 15.0)
        : (compact ? 22.0 : AgendaProTokens.cardTimeSize);
    final noteSize = _sheet
        ? 10.5
        : (compact ? 13.0 : AgendaProTokens.cardTimeNoteSize);
    final width = _sheet
        ? (h! < 72 ? 44.0 : 48.0)
        : (compact ? 58.0 : AgendaProTokens.cardTimeWidth);
    // MASTER: o horário começa a 76px da borda do card (x148 na referência,
    // com o card em x72) e o divisor vertical fica a 192px — a coluna do tempo
    // é um MEDIDOR largo, com respiro próprio antes do divisor.
    final hPadLeft = _sheet
        ? AgendaProTokens.spaceSm
        : (compact ? AgendaProTokens.spaceXs : 44.0);
    final hPadRight = _sheet
        ? 6.0
        : (compact ? AgendaProTokens.spaceXs : 16.0);
    return Padding(
      padding: EdgeInsets.only(
        left: hPadLeft,
        right: hPadRight,
        top: _sheet ? _sheetPadV : AgendaProTokens.spaceMd + 2,
        bottom: _sheet ? _sheetPadV : AgendaProTokens.spaceMd + 2,
      ),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment:
              _sheet ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Text(
              _tabularTime(occupancy.start),
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontSize: timeSize,
                height: 1.1,
                fontWeight: _sheet ? FontWeight.w600 : FontWeight.w500,
                color: _sheet
                    ? AgendaProTokens.textPrimary
                    : AgendaProTokens.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (showEnd) ...[
              SizedBox(height: _sheet ? 3 : 6),
              Text(
                'às ${_tabularTime(occupancy.end)}',
                key: Key('agenda_item_end_time_${occupancy.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: noteSize,
                  height: 1.2,
                  fontWeight: FontWeight.w300,
                  color: AgendaProTokens.textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Conteúdo do canal — TÍTULO → LOCALIZAÇÃO → ESTADO, alinhado à esquerda.
  ///
  /// MASTER REFERENCE (escala medida): o título tem tinta de 18px de caixa
  /// ("BINGO" em y347→y364) e o local 14px, com respiro generoso entre eles —
  /// é o que dá ao card os ~157px de altura da referência.
  ///
  /// Na FOLHA DO DIA a hierarquia é a MESMA, só que a quantidade de linhas
  /// visíveis acompanha a altura reservada ao bloco.
  Widget _contentColumn(AgendaOccupancy occupancy, {bool tight = false}) {
    final h = widget.sheetHeight ?? 0;
    // Degraus DERIVADOS DO CONTEÚDO (não de números mágicos): cada linha só
    // aparece quando a altura reservada comprova que ela cabe — assim o bloco
    // nunca corta o título, esconde a anotação por 4px ou estoura 1px.
    final titleSize = _sheet
        ? (h >= 104
              ? 18.0
              : (h >= 74 ? 16.5 : 15.0))
        : AgendaProTokens.cardTitleSize;
    final lineHeight = titleSize * 1.2;
    // gap + altura de linha do local / da anotação na folha.
    const localBlock = 4 + 12 * 1.3;
    const noteBlock = 4 + 10.5 * 1.35;
    // Folga de segurança: as métricas de linha variam com a fonte resolvida
    // (Ahem nos testes, Inter no produto) — o degrau só é usado com sobra
    // comprovada, nunca no limite. É o que garante zero overflow real.
    const safety = 8.0;
    // O espaço só é reservado para linhas que EXISTEM: um bloco sem local não
    // perde a anotação por causa de um local que nunca seria desenhado.
    final hasLocal = _localText(occupancy) != null;
    final hasNote = _annotationText(occupancy) != null;
    final base = _sheetPadV * 2 + lineHeight + safety;
    final showLocal = !_sheet || (hasLocal && h >= base + localBlock);
    final titleLines = !_sheet
        ? 2
        : (h >= base + lineHeight + (hasLocal ? localBlock : 0) ? 2 : 1);
    final showNotes =
        !_sheet ||
        (hasNote &&
            h >=
                base +
                    (titleLines == 2 ? lineHeight : 0) +
                    (showLocal ? localBlock : 0) +
                    noteBlock);
    final hPad = _sheet
        ? AgendaProTokens.spaceMd - 4
        : (tight ? AgendaProTokens.spaceMd : AgendaProTokens.spaceLg);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: hPad,
        vertical: _sheet ? _sheetPadV : 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            _sheet ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          // TÍTULO — elegante, próximo da barra, protagonista do conteúdo.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  occupancy.title,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w600,
                    color: AgendaProTokens.textPrimary,
                    height: 1.2,
                  ),
                ),
              ),
              if (widget.highlightConflict) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: EdgeInsets.only(top: _sheet ? 2 : 0),
                  child: _conflictTag(compact: _sheet),
                ),
              ],
            ],
          ),
          if (showLocal && _localText(occupancy) != null) ...[
            SizedBox(height: tight ? AgendaProTokens.spaceSm : (_sheet ? 4 : 10)),
            // Localização — discreta, sempre abaixo do título.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(
                    Icons.place_outlined,
                    size: _sheet ? 12 : 14,
                    color: AgendaProTokens.textMuted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _localText(occupancy)!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: _sheet
                          ? 12.0
                          : AgendaProTokens.cardLocaleSize,
                      color: AgendaProTokens.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ],
          // PLAY AJUSTE FINAL §3 — pequena ANOTAÇÃO complementar abaixo do
          // compromisso: fonte menor, cinza, discreta. Não compete com o nome
          // e só aparece quando houver informação (Observações do bloqueio).
          if (showNotes && _annotationText(occupancy) != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                _annotationText(occupancy)!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: _sheet ? 10.5 : AgendaProTokens.cardNoteSize,
                  color: AgendaProTokens.textMuted,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _conflictTag({bool compact = false}) {
    // Etiqueta CONTORNADA (EDL v1.0): borda dourada contínua SEM preenchimento
    // — o conflito é sinalizado pelo contorno + LED no card, nunca por um
    // bloco preenchido.
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : AgendaProTokens.spaceSm,
        vertical: compact ? 1 : 3,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine - 1),
        border: Border.all(
          color: AgendaProTokens.statusConflict.withValues(alpha: 0.75),
          width: 1,
        ),
      ),
      child: Text(
        'CONFLITO',
        style: TextStyle(
          fontSize: compact ? 9 : 10,
          fontWeight: FontWeight.w700,
          color: AgendaProTokens.statusConflict,
          letterSpacing: compact ? 0.8 : 1.1,
        ),
      ),
    );
  }

  String _tabularTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String? _localText(AgendaOccupancy occupancy) {
    final venue = occupancy.venue?.trim();
    final address = occupancy.localAddress?.trim();
    if ((venue == null || venue.isEmpty) &&
        (address == null || address.isEmpty)) {
      return null;
    }
    final parts = <String>[
      if (venue != null && venue.isNotEmpty) venue,
      if (address != null && address.isNotEmpty) address,
    ];
    return parts.join(' · ');
  }

  /// PLAY AJUSTE FINAL §3 — anotação complementar discreta do compromisso.
  /// Retorna null (sem linha) quando não há Observações no bloqueio.
  String? _annotationText(AgendaOccupancy occupancy) {
    final notes = occupancy.notes?.trim();
    if (notes == null || notes.isEmpty) {
      return null;
    }
    // Não duplica visualmente quando a observação coincide com o local.
    final local = _localText(occupancy);
    return notes == local ? null : notes;
  }
}
