import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';

/// AgendaPRO Power Mode — módulo físico de **channel strip** (maestro) (PLAY
/// 021 / Seção 17 + MASTER REFERENCE).
///
/// **NÃO é um switch convencional** (sem trilho/thumb/toggle). É um bloco
/// usinado onde **OPERAÇÃO e LIFE são SEMPRE visíveis** como dois canais de
/// um channel strip, cada um com seu LED piloto:
///
/// - Channel OPERAÇÃO ativo → LED **gold** (#D4AF37) aceso (6–8px) com emissão.
/// - Channel LIFE ativo        → LED gold aceso.
/// - O canal inativo fica com LED **cinza apagado** — ambos os rótulos e
///   pilotos presentes, o estado é lido pela luz.
///
/// A luz é o protagonista; o texto de cada canal apenas confirma. Cyan é
/// reservado ao foco de teclado/interação (nunca compete com o gold).
class AgendaPowerModeSwitch extends StatefulWidget {
  const AgendaPowerModeSwitch({
    super.key,
    this.active = false,
    this.label,
    this.readOnly = false,
    this.commercialCount,
    this.lifeCount,
    this.compact = false,
    required this.onChanged,
  });

  /// True = Power Mode LIFE ativo (channel LIFE aceso). O channel OPERAÇÃO
  /// acende quando false. (Contract ligado ao header: `powerModeOn: scope==life`.)
  final bool active;

  /// Rótulo legado opcional — mantido por compatibilidade da API. O módulo
  /// renderiza sempre os dois canais OPERAÇÃO / LIFE (MASTER REFERENCE).
  final String? label;

  /// PLAY 022 (estrutural): readOnly = funcionalidade ainda NÃO implementada.
  /// O módulo exibe o estado atual (status do produto) sem affordance de
  /// switch: sem hover, sem ripple, sem anatomia de clique. Preparado para
  /// evolução futura (quando readOnly=false volta a ser interativo).
  final bool readOnly;

  /// PLAY 024 §10 — contadores discretos de cada modo, mostrados ao lado do
  /// rótulo (ex.: "OPERAÇÃO (18) / LIFE (7)"). Valores REAIS, nunca
  /// hardcoded; nulos ocultam o contador.
  final int? commercialCount;
  final int? lifeCount;

  /// Variante de FAIXA: reduz paddings, LED e corpo do rótulo para o canal
  /// caber na barra superior da referência (uma linha, sem espremer a busca).
  /// O estado e a leitura LED+texto continuam idênticos.
  final bool compact;

  /// Contrato de estado do sistema exposto para observadores externos.
  final ValueChanged<bool> onChanged;

  @override
  State<AgendaPowerModeSwitch> createState() => _AgendaPowerModeSwitchState();
}

class _AgendaPowerModeSwitchState extends State<AgendaPowerModeSwitch> {
  bool _focused = false;

  void _handleTap() => widget.onChanged(!widget.active);

  Widget _channel({
    required bool lit,
    required String text,
    bool disabled = false,
    int? count,
  }) {
    final compact = widget.compact;
    final ledColor = lit
        ? AgendaProTokens.primaryAction
        : (disabled ? AgendaProTokens.textMuted : AgendaProTokens.statusBlock);
    final label = count != null ? '$text ($count)' : text;
    return Semantics(
      label: label,
      value: disabled ? 'indisponível' : (lit ? 'ativo' : 'inativo'),
      selected: lit,
      enabled: !disabled,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 5 : AgendaProTokens.spaceSm,
          vertical: 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 10 : 13,
              height: compact ? 10 : 13,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF232325), Color(0xFF0E0E10)],
                ),
                border: Border.all(color: const Color(0xFF2C2C2E)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xFF3A3A3C),
                    blurRadius: 0,
                    spreadRadius: 0,
                    offset: Offset(0, -1),
                  ),
                  BoxShadow(
                    color: Color(0xCC000000),
                    blurRadius: 3,
                    spreadRadius: 1,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: AnimatedContainer(
                duration: AgendaProTokens.microInteractionDuration,
                curve: AgendaProTokens.microInteractionCurve,
                width: compact ? 5 : 6,
                height: compact ? 5 : 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ledColor,
                  boxShadow: lit
                      ? [
                          BoxShadow(
                            color: ledColor,
                            blurRadius: 2,
                            spreadRadius: 1,
                            offset: Offset.zero,
                          ),
                          BoxShadow(
                            color: ledColor.withValues(alpha: 0.55),
                            blurRadius: 5,
                            spreadRadius: 1,
                            offset: Offset.zero,
                          ),
                          BoxShadow(
                            color: ledColor.withValues(alpha: 0.22),
                            blurRadius: 9,
                            spreadRadius: 2,
                            offset: Offset.zero,
                          ),
                        ]
                      : const [],
                ),
              ),
            ),
            SizedBox(width: compact ? 3 : AgendaProTokens.spaceXs),
            Text(
              label,
              style: AgendaProTokens.typoWordmark.copyWith(
                color: disabled
                    ? AgendaProTokens.textMuted
                    : lit
                    ? AgendaProTokens.textSecondary
                    : AgendaProTokens.textMuted,
                fontSize: compact ? 9.5 : 10,
                letterSpacing: compact ? 0.35 : 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final readOnly = widget.readOnly;

    // PLAY 022 (estrutural): em readOnly o módulo NÃO é um switch que alterna.
    // É um display do status atual — OPERAÇÃO aceso, LIFE desabilitado — sem
    // hover, ripple ou anatomia de clique.
    if (readOnly) {
      return Semantics(
        label: 'Modo Operação',
        value: 'ativo',
        selected: true,
        child: ExcludeSemantics(
          child: _moduleShell(
            focused: false,
            children: [
              _channel(
                lit: true,
                text: 'OPERAÇÃO',
                count: widget.commercialCount,
              ),
              Container(width: 1, height: 16, color: AgendaProTokens.border),
              _channel(
                lit: false,
                disabled: true,
                text: 'LIFE',
                count: widget.lifeCount,
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      // PLAY CORREÇÃO §2 — `active` significa LIFE (contract do onChanged que
      // o header liga a Life). Ajustado para o rótulo semântico correto.
      label: active ? 'Modo Life' : 'Modo Operação',
      value: active ? 'ativo' : 'inativo',
      button: true,
      toggled: active,
      onTap: _handleTap,
      child: FocusableActionDetector(
        onFocusChange: (focused) => setState(() => _focused = focused),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _handleTap();
              return null;
            },
          ),
        },
        child: InkWell(
          key: const Key('agenda_power_mode_switch'),
          onTap: _handleTap,
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
          splashFactory: InkRipple.splashFactory,
          child: _moduleShell(
            focused: _focused,
            children: [
              // PLAY CORREÇÃO §2 — os LEDs refletiam o estado INVERTIDO:
              // `active` significa LIFE, mas acendia o canal OPERAÇÃO. A origem
              // era a vinculação do LED ao `active`, não um mapeamento de dados
              // (o filtro/counters/cor já derivavam da coleção correta). Agora
              // a luz acende o canal semanticamente correto: OPERAÇÃO quando
              // NÃO active; LIFE quando active.
              _channel(
                lit: !active,
                text: 'OPERAÇÃO',
                count: widget.commercialCount,
              ),
              Container(width: 1, height: 16, color: AgendaProTokens.border),
              _channel(lit: active, text: 'LIFE', count: widget.lifeCount),
            ],
          ),
        ),
      ),
    );
  }

  /// Casca usinada do channel strip (OPERAÇÃO | LIFE) — compartilhada entre o
  /// display readOnly e o modo interativo, preservando layout e identidade.
  Widget _moduleShell({required bool focused, required List<Widget> children}) {
    return AnimatedContainer(
      duration: AgendaProTokens.microInteractionDuration,
      curve: AgendaProTokens.microInteractionCurve,
      constraints: const BoxConstraints(minHeight: 34),
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 2 : AgendaProTokens.spaceXs,
        vertical: AgendaProTokens.spaceXs,
      ),
      // Corpo de alumínio anodizado escuro com topo de vidro refinado:
      // camadas de luz (glass top + bezel metálico) + MAIOR profundidade
      // de empilhamento (stacks: 2) para o módulo ELEVAR-SE fisicamente
      // sobre o painel (shadow de elevação física de peça, não de app).
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusMachine,
        edge: focused ? AgendaProTokens.interaction : AgendaProTokens.border,
        shadows: [
          ...AgendaProTokens.glassTopSheen(),
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(stacks: 2),
          ...AgendaProTokens.keyPressDepth(pressed: false),
          // Sombra de contato larga sob a peça — elevação física real.
          const BoxShadow(
            color: Color(0x59000000),
            blurRadius: 6,
            spreadRadius: 1,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Container(
        height: 28,
        padding: const EdgeInsets.all(2),
        // Placa de vidro escurecido recuada atrás do channel strip.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            AgendaProTokens.radiusMachine - 2,
          ),
          color: const Color(0xFF151516),
          border: Border.all(color: const Color(0xFF262628)),
        ),
        child: Stack(
          // O módulo precisa ter LARGURA INTRÍNSECA (é um console, não uma
          // barra): o filho central dimensiona o Stack e os parafusos ficam
          // posicionados nos cantos. Antes, `Center` e os `Align` sem fator
          // expandiam para a largura toda e o switch esticava pela linha do
          // cabeçalho, forçando a quebra do cluster em várias linhas.
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.center,
              widthFactor: 1,
              heightFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: children,
              ),
            ),
            Positioned(
              top: 0,
              left: 1,
              child: AgendaProTokens.machinedScrew(size: 5.5),
            ),
            Positioned(
              top: 0,
              right: 1,
              child: AgendaProTokens.machinedScrew(size: 5.5),
            ),
            Positioned(
              bottom: 0,
              left: 1,
              child: AgendaProTokens.machinedScrew(size: 5.5),
            ),
            Positioned(
              bottom: 0,
              right: 1,
              child: AgendaProTokens.machinedScrew(size: 5.5),
            ),
          ],
        ),
      ),
    );
  }
}
