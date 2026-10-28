import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';

/// Modos de visualização da Agenda — "Dia | Semana | Mês | Lista".
///
/// A referência aprovada ("Agenda Inteligente em Preto e Dourado") apresenta os
/// quatro modos como ABAS de texto na barra superior. A aba ATIVA é um retângulo
/// de cantos arredondados com CONTORNO dourado fino e rótulo dourado; as demais
/// ficam em cinza claro, sem fundo. É o único ponto de dourado da faixa além do
/// CTA — por isso a leitura é imediata.
/// Todos consomem a MESMA coleção única filtrada por OPERAÇÃO x LIFE.
enum AgendaViewMode { day, week, month, list }

class AgendaViewModeToggle extends StatelessWidget {
  const AgendaViewModeToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final AgendaViewMode value;
  final ValueChanged<AgendaViewMode> onChanged;

  /// Altura da pílula da aba ativa — medida na referência: 52px.
  static const double tabHeight = 52.0;

  static const _options = <(AgendaViewMode, String)>[
    (AgendaViewMode.day, 'Hoje'),
    (AgendaViewMode.week, 'Semana'),
    (AgendaViewMode.month, 'Mês'),
    (AgendaViewMode.list, 'Lista'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('agenda_view_mode_toggle'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (mode, label) in _options) _tab(mode, label),
      ],
    );
  }

  Widget _tab(AgendaViewMode mode, String label) {
    final selected = mode == value;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('agenda_view_${mode.name}'),
          onTap: () => onChanged(mode),
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
          hoverColor: AgendaProTokens.primaryAction.withValues(alpha: 0.08),
          child: Padding(
            // Vão de 26px de cada lado medido na referência: com a pílula
            // ativa em 386→494 e os rótulos em 422/545/656/739, o grupo
            // termina em ~800 (referência: 794).
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: SizedBox(
              height: tabHeight,
              child: Center(
                child: AnimatedContainer(
                  duration: AgendaProTokens.microInteractionDuration,
                  curve: AgendaProTokens.microInteractionCurve,
                  height: tabHeight,
                  padding: EdgeInsets.symmetric(
                    horizontal: selected ? 10 : 0,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // Referência: contorno dourado fino sobre o preto da
                    // faixa — nunca preenchimento sólido (o ouro maciço fica
                    // reservado ao CTA "+ Novo evento").
                    color: selected
                        ? const Color(0x1A000000)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: selected
                        ? Border.all(
                            color: AgendaProTokens.primaryAction.withValues(
                              alpha: 0.85,
                            ),
                          )
                        : null,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.1,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected
                          ? AgendaProTokens.primaryAction
                          : AgendaProTokens.textSecondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
