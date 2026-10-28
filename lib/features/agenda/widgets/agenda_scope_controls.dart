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
    this.dense = false,
  });

  final bool powerModeOn;
  final ValueChanged<bool> onPowerModeChanged;
  final bool powerReadOnly;
  final bool commercialSource;
  final ValueChanged<bool> onSourceChanged;
  final int? commercialCount;
  final int? lifeCount;

  /// Variante de CELULAR: `OPERAÇÃO | LIFE` e `REAL | MASTER` em duas pílulas
  /// finas, do mesmo peso visual das demais linhas de controle. O console
  /// usinado do cabeçalho de desktop tem 48px de altura e um chassi metálico
  /// que, na largura do iPhone, virava a peça mais pesada da tela — acima da
  /// própria CTA. As duas funções, os rótulos e as chaves continuam idênticos.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (dense) {
      return Row(
        key: const Key('agenda_scope_controls'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _DenseSegmented(
            segments: [
              _DenseSegment(
                label: 'OPERAÇÃO',
                selected: !powerModeOn,
                onTap: () => onPowerModeChanged(false),
              ),
              _DenseSegment(
                label: 'LIFE',
                selected: powerModeOn,
                onTap: () => onPowerModeChanged(true),
              ),
            ],
            tapKey: const Key('agenda_power_mode_switch'),
          ),
          const SizedBox(width: 8),
          _DenseSegmented(
            segments: [
              _DenseSegment(
                label: 'REAL',
                selected: !commercialSource,
                onTap: () => onSourceChanged(false),
                segmentKey: const Key('agenda_source_real'),
              ),
              _DenseSegment(
                label: 'MASTER',
                selected: commercialSource,
                onTap: () => onSourceChanged(true),
                segmentKey: const Key('agenda_source_master'),
              ),
            ],
          ),
        ],
      );
    }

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

class _DenseSegment {
  const _DenseSegment({
    required this.label,
    required this.selected,
    required this.onTap,
    this.segmentKey,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Key? segmentKey;
}

class _DenseSegmented extends StatelessWidget {
  const _DenseSegmented({required this.segments, this.tapKey});

  final List<_DenseSegment> segments;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AgendaProTokens.surface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AgendaProTokens.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final segment in segments)
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: segment.segmentKey ?? tapKey,
                onTap: segment.onTap,
                borderRadius: BorderRadius.circular(7),
                child: AnimatedContainer(
                  duration: AgendaProTokens.microInteractionDuration,
                  curve: AgendaProTokens.microInteractionCurve,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: segment.selected
                        ? AgendaProTokens.primaryAction.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: segment.selected
                          ? AgendaProTokens.primaryAction.withValues(alpha: 0.5)
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    segment.label,
                    style: AgendaProTokens.typoOverline.copyWith(
                      fontSize: 8.5,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                      color: segment.selected
                          ? AgendaProTokens.primaryAction
                          : AgendaProTokens.textMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
