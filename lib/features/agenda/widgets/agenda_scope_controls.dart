import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import 'agenda_power_mode_switch.dart';
import 'agenda_source_toggle.dart';

/// SELETOR DE ESCOPO E FONTE da Agenda (OPERAÇÃO/LIFE + REAL/MASTER).
///
/// Na referência aprovada (`Mockup da Agenda OPPER PRO`) a faixa de comando
/// tem apenas marca, abas, busca, CTA e conta — o seletor de escopo não
/// aparece. Ele é FUNCIONAL (filtra a coleção única e alterna o cenário
/// MASTER), então vive aqui, discreto, no cabeçalho da vista, onde a
/// referência deixa espaço livre.
class AgendaScopeControls extends StatelessWidget {
  const AgendaScopeControls({
    super.key,
    required this.powerModeOn,
    required this.onPowerModeChanged,
    required this.commercialSource,
    required this.onSourceChanged,
    this.powerReadOnly = false,
    this.commercialCount,
    this.lifeCount,
  });

  final bool powerModeOn;
  final ValueChanged<bool> onPowerModeChanged;
  final bool powerReadOnly;
  final bool commercialSource;
  final ValueChanged<bool> onSourceChanged;
  final int? commercialCount;
  final int? lifeCount;

  @override
  Widget build(BuildContext context) {
    // WRAP em vez de Row: em telas estreitas (360px) os dois controles somados
    // não cabem numa linha e estouravam o cabeçalho da vista. Com Wrap eles
    // descem para a linha seguinte em vez de cortar qualquer controle. Em
    // telas largas o comportamento é idêntico ao de antes (uma única linha).
    return Wrap(
      key: const Key('agenda_scope_controls'),
      spacing: AgendaProTokens.spaceSm,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AgendaPowerModeSwitch(
          // Variante de FAIXA: o canal entra compacto para caber no cabeçalho
          // da vista sem competir com a data do dia.
          compact: true,
          active: powerModeOn,
          readOnly: powerReadOnly,
          commercialCount: commercialCount,
          lifeCount: lifeCount,
          onChanged: onPowerModeChanged,
        ),
        AgendaSourceToggle(
          commercial: commercialSource,
          onChanged: onSourceChanged,
        ),
      ],
    );
  }
}
