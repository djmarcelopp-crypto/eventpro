import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';

/// AgendaPRO view mode — "Dia | Mês | Lista" segmented control (PLAY 021).
///
/// Pill-shaped segmented toggle using the premium token language: inactive
/// segments are neutral, the active segment is gold-tinted, focus uses cyan
/// (interaction only).
enum AgendaViewMode { day, month, list }

class AgendaViewModeToggle extends StatelessWidget {
  const AgendaViewModeToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final AgendaViewMode value;
  final ValueChanged<AgendaViewMode> onChanged;

  static const _options = <(AgendaViewMode, String, bool)>[
    // PLAY 025: os três modos são FUNCIONAIS — "Dia" (layout atual), "Mês"
    // (calendário mensal) e "Lista" (visão cronológica). Todos consomem a
    // MESMA coleção única filtrada pelo modo ativo (OPERAÇÃO x LIFE).
    (AgendaViewMode.day, 'Dia', true),
    (AgendaViewMode.month, 'Mês', true),
    (AgendaViewMode.list, 'Lista', true),
  ];

  @override
  Widget build(BuildContext context) {
    // Módulo de chaves: painel graphite com filete de chassi e cavidade que
    // abriga as teclas Dia/Mês/Lista (sensing de console, não pill de app).
    return Container(
      key: const Key('agenda_view_mode_toggle'),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusMachine,
        edge: AgendaProTokens.border,
        shadows: AgendaProTokens.hardwareDepth(stacks: 1),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (mode, label, enabled) in _options)
            _segment(mode, label, enabled: enabled),
        ],
      ),
    );
  }

  Widget _segment(AgendaViewMode mode, String label, {required bool enabled}) {
    final selected = mode == value;
    return _Segment(
      key: Key('agenda_view_${mode.name}'),
      label: label,
      selected: selected,
      enabled: enabled,
      onTap: enabled ? () => onChanged(mode) : null,
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;

  /// True quando a tecla corresponde a funcionalidade REALMENTE disponível.
  /// False = recurso previsto mas ainda não implementado (disabled).
  final bool enabled;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // PLAY 022 (estrutural): tecla DESABILITADA não tem hover, ripple nem
    // cursor de clique — apenas aparência de recurso previsto. A tecla
    // habilitada ("Dia") mantém o comportamento normal.
    return AbsorbPointer(
      absorbing: !enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          canRequestFocus: enabled,
          mouseCursor: enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          splashFactory: enabled
              ? InkRipple.splashFactory
              : NoSplash.splashFactory,
          highlightColor: enabled ? null : Colors.transparent,
          hoverColor: enabled ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(
            AgendaProTokens.radiusMachine - 1,
          ),
          child: AnimatedContainer(
            duration: AgendaProTokens.microInteractionDuration,
            curve: AgendaProTokens.microInteractionCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: AgendaProTokens.spaceSm + 2,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? AgendaProTokens.primaryAction
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(
                AgendaProTokens.radiusMachine - 1,
              ),
              border: Border.all(
                color: selected
                    ? AgendaProTokens.primaryAction
                    : AgendaProTokens.border,
              ),
              boxShadow: AgendaProTokens.keyPressDepth(pressed: selected),
            ),
            child: Text(
              label,
              style: AgendaProTokens.typoBody.copyWith(
                color: !enabled
                    ? AgendaProTokens.textMuted
                    : selected
                    ? AgendaProTokens.textOnGold
                    : AgendaProTokens.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
                height: 1.2,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
