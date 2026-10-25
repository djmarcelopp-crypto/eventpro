import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import '../widgets/agenda_occupancy_list_item.dart';

/// PLAY 025 — VISTA EM LISTA (modo "Lista" do Dia | Mês | Lista).
///
/// Visão cronológica de TODOS os compromissos do mês visível, agrupada por
/// dia, usando o MESMO card oficial ([AgendaOccupancyListItem]) para manter a
/// identidade visual da MASTER REFERENCE. Consome a mesma coleção única
/// filtrada pelo modo ativo (OPERAÇÃO x LIFE).
class AgendaListView extends StatelessWidget {
  const AgendaListView({
    super.key,
    required this.month,
    required this.occupancies,
    required this.onTapOccupancy,
    this.onPreviousMonth,
    this.onNextMonth,
    this.onToday,
    this.scopeControls,
    this.height,
  });

  final DateTime month;
  final List<AgendaOccupancy> occupancies;
  final ValueChanged<AgendaOccupancy> onTapOccupancy;
  final VoidCallback? onPreviousMonth;
  final VoidCallback? onNextMonth;
  final VoidCallback? onToday;

  /// Seletor de escopo/fonte (a referência não o exibe na faixa de comando).
  final Widget? scopeControls;

  /// Altura do corpo da Agenda. O painel é uma SUPERFÍCIE da página: com
  /// poucos compromissos ele ainda preenche a área (nunca vira uma faixa solta
  /// no topo com um vazio preto embaixo).
  final double? height;

  @override
  Widget build(BuildContext context) {
    // LISTA = o MÊS VISÍVEL, nada além dele. Antes a vista recebia o mês mas
    // agrupava a coleção inteira (compromissos de outros meses apareciam sem
    // navegação). O recorte usa a MESMA regra de sobreposição da folha do dia,
    // então um compromisso que cruza a virada do mês aparece no mês em que
    // começa e a lista continua cronológica.
    final monthStart = DateTime(month.year, month.month);
    final monthEnd = DateTime(month.year, month.month + 1);
    final sorted = occupancies
        .where((o) => o.start.isBefore(monthEnd) && o.end.isAfter(monthStart))
        .toList(growable: false)
      ..sort((a, b) => a.start.compareTo(b.start));

    final grouped = <DateTime, List<AgendaOccupancy>>{};
    for (final item in sorted) {
      final key = DateTime(item.start.year, item.start.month, item.start.day);
      grouped.putIfAbsent(key, () => []).add(item);
    }

    return Container(
      key: const Key('agenda_list_view'),
      constraints: height == null
          ? null
          : BoxConstraints(minHeight: height! > 40 ? height! - 40 : height!),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusChassis,
        shadows: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(sorted.length),
          const SizedBox(height: 14),
          if (grouped.isEmpty)
            _emptyState()
          else
            for (final entry in grouped.entries) ...[
              _dayHeader(entry.key),
              const SizedBox(height: 8),
              for (var i = 0; i < entry.value.length; i++) ...[
                AgendaOccupancyListItem(
                  key: Key('agenda_list_item_${entry.value[i].id}'),
                  occupancy: entry.value[i],
                  onTap: () => onTapOccupancy(entry.value[i]),
                  highlightConflict: _isConflicting(
                    entry.value[i],
                    entry.value,
                  ),
                ),
                if (i < entry.value.length - 1) const SizedBox(height: 8),
              ],
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }

  Widget _header(int count) {
    // DOIS GRUPOS independentes: navegação do mês à esquerda, resumo + Hoje à
    // direita. Cada grupo cede com FittedBox antes de estourar — em janela
    // estreita o cabeçalho encolhe, nunca corta controles.
    final left = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'LISTA',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AgendaProTokens.primaryAction,
            letterSpacing: 2.4,
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          key: const Key('agenda_list_previous'),
          onPressed: onPreviousMonth,
          tooltip: 'Mês anterior',
          iconSize: 20,
          visualDensity: VisualDensity.compact,
          color: AgendaProTokens.textSecondary,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text(
          _monthLabel(month).toUpperCase(),
          style: AgendaProTokens.typoOverline.copyWith(
            color: AgendaProTokens.textSecondary,
            letterSpacing: 1.6,
          ),
        ),
        IconButton(
          key: const Key('agenda_list_next'),
          onPressed: onNextMonth,
          tooltip: 'Próximo mês',
          iconSize: 20,
          visualDensity: VisualDensity.compact,
          color: AgendaProTokens.textSecondary,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );

    final right = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (scopeControls != null) ...[
          scopeControls!,
          const SizedBox(width: 14),
        ],
        Text(
          count == 0
              ? 'Sem compromissos'
              : '$count ${count == 1 ? 'compromisso' : 'compromissos'}',
          style: AgendaProTokens.typoStatusBar.copyWith(
            color: AgendaProTokens.textMuted,
          ),
        ),
        const SizedBox(width: 10),
        InkWell(
          key: const Key('agenda_list_today'),
          onTap: onToday,
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
              border: Border.all(
                color: AgendaProTokens.primaryAction.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              'Hoje',
              style: TextStyle(
                fontSize: 11,
                height: 1.1,
                fontWeight: FontWeight.w600,
                color: AgendaProTokens.primaryAction,
              ),
            ),
          ),
        ),
      ],
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: left,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: right,
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Padding(
      key: const Key('agenda_list_empty'),
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Icon(
            Icons.event_note_outlined,
            size: 26,
            color: AgendaProTokens.primaryAction.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 10),
          Text(
            'Nenhum compromisso em ${_monthLabel(month)}.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AgendaProTokens.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayHeader(DateTime day) {
    const weekDays = [
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
      'Domingo',
    ];
    const months = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];
    final label =
        '${weekDays[day.weekday - 1]}, ${day.day} de ${months[day.month - 1]}';
    return Text(
      label,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AgendaProTokens.primaryAction,
        letterSpacing: 1.6,
      ),
    );
  }

  static String _monthLabel(DateTime date) {
    const months = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  bool _isConflicting(AgendaOccupancy item, List<AgendaOccupancy> others) {    for (final candidate in others) {
      if (identical(candidate, item)) continue;
      if (item.start.isBefore(candidate.end) &&
          candidate.start.isBefore(item.end)) {
        return true;
      }
    }
    return false;
  }
}
