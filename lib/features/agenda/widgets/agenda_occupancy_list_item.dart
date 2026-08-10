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
class AgendaOccupancyListItem extends StatefulWidget {
  const AgendaOccupancyListItem({
    super.key,
    required this.occupancy,
    required this.onTap,
    this.highlightConflict = false,
  });

  final AgendaOccupancy occupancy;
  final VoidCallback onTap;

  /// True quando o compromisso sobrepõe outro no mesmo dia — exibe a tag
  /// **CONFLITO** em ouro (o freeze). Additive; padrão falso.
  final bool highlightConflict;

  @override
  State<AgendaOccupancyListItem> createState() => _AgendaOccupancyListItemState();
}

class _AgendaOccupancyListItemState extends State<AgendaOccupancyListItem> {
  bool _hovered = false;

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
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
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
                        left: compact
                            ? AgendaProTokens.spaceSm
                            : AgendaProTokens.spaceMd,
                        top: AgendaProTokens.spaceMd + (compact ? 8 : 16),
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
                    _timeMeterColumn(
                      occupancy,
                      compact: compact,
                    ),
                    // (c) Divisor vertical de 3px na cor semântica (MASTER).
                    Container(
                      width: AgendaProTokens.cardDividerWidth,
                      margin: const EdgeInsets.symmetric(
                        vertical: AgendaProTokens.spaceMd,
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
                      child: _contentColumn(
                        occupancy,
                        tight: compact,
                      ),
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

  /// Coluna do HORÁRIO (anat. aprovada) — QUIETO e tabular (PREMIUM FINISH):
  /// o NOME do evento é o protagonista; a hora é discreta, Inter tabular,
  /// peso leve, cor secundária. O estado vive no LED + divisor à esquerda.
  Widget _timeMeterColumn(
    AgendaOccupancy occupancy, {
    bool compact = false,
  }) {
    final timeSize = compact ? 20.0 : 24.0;
    final width = compact ? 48.0 : 72.0;
    final hPad = compact
        ? AgendaProTokens.spaceXs
        : AgendaProTokens.spaceMd;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: hPad,
        vertical: AgendaProTokens.spaceMd + (compact ? 2 : 8),
      ),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _tabularTime(occupancy.start),
              style: TextStyle(
                fontSize: timeSize,
                height: 1.0,
                fontWeight: FontWeight.w500,
                color: AgendaProTokens.textSecondary,
                fontFeatures: const [
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Conteúdo do canal — TÍTULO → LOCALIZAÇÃO → ESTADO, alinhado à esquerda.
  Widget _contentColumn(
    AgendaOccupancy occupancy, {
    bool tight = false,
  }) {
    final hPad = tight ? AgendaProTokens.spaceMd : AgendaProTokens.spaceLg;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: hPad,
        vertical: AgendaProTokens.spaceMd + 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // TÍTULO — elegante, próximo da barra, protagonista do conteúdo.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  occupancy.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AgendaProTokens.cardTitleSize + 1,
                    fontWeight: FontWeight.w600,
                    color: AgendaProTokens.textPrimary,
                    height: 1.2,
                  ),
                ),
              ),
              if (widget.highlightConflict) ...[
                const SizedBox(width: 10),
                _conflictTag(),
              ],
            ],
          ),
          const SizedBox(height: AgendaProTokens.spaceSm),
          // Localização — discreta, sempre abaixo do título.
          if (_localText(occupancy) != null) ...[
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 12,
                  color: AgendaProTokens.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _localText(occupancy)!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AgendaProTokens.cardLocaleSize,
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
          if (_annotationText(occupancy) != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                _annotationText(occupancy)!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: AgendaProTokens.cardNoteSize,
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

  Widget _conflictTag() {
    // Etiqueta CONTORNADA (EDL v1.0): borda dourada contínua SEM preenchimento
    // — o conflito é sinalizado pelo contorno + LED no card, nunca por um
    // bloco preenchido.
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AgendaProTokens.spaceSm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine - 1),
        border: Border.all(
          color: AgendaProTokens.statusConflict.withValues(alpha: 0.75),
          width: 1,
        ),
      ),
      child: const Text(
        'CONFLITO',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AgendaProTokens.statusConflict,
          letterSpacing: 1.1,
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
