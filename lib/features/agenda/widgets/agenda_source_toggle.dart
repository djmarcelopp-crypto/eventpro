import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';

/// AgendaPRO data-source selector — "REAL | MASTER" segmented control.
///
/// Switches between the REAL persisted data (default; created blocks and
/// quotes show up) and the frozen COMMERCIAL MASTER REFERENCE scenario
/// (08/08). Uses the exact same premium segmented vocabulary as the
/// view-mode toggle: graphite chassis, gold active segment.
class AgendaSourceToggle extends StatelessWidget {
  const AgendaSourceToggle({
    super.key,
    required this.commercial,
    required this.onChanged,
  });

  /// When true, MASTER is active; otherwise REAL.
  final bool commercial;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('agenda_source_toggle'),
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
          _segment(
            key: const Key('agenda_source_real'),
            label: 'REAL',
            selected: !commercial,
            onTap: commercial ? () => onChanged(false) : null,
          ),
          _segment(
            key: const Key('agenda_source_master'),
            label: 'MASTER',
            selected: commercial,
            onTap: commercial ? null : () => onChanged(true),
          ),
        ],
      ),
    );
  }

  Widget _segment({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine - 1),
        child: AnimatedContainer(
          duration: AgendaProTokens.microInteractionDuration,
          curve: AgendaProTokens.microInteractionCurve,
          padding: const EdgeInsets.symmetric(
            horizontal: AgendaProTokens.spaceSm - 2,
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
              color: selected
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
    );
  }
}
