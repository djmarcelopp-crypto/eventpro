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
  });

  final DateTime month;
  final List<AgendaOccupancy> occupancies;
  final ValueChanged<AgendaOccupancy> onTapOccupancy;

  @override
  Widget build(BuildContext context) {
    final sorted = [...occupancies]..sort((a, b) => a.start.compareTo(b.start));

    final grouped = <DateTime, List<AgendaOccupancy>>{};
    for (final item in sorted) {
      final key = DateTime(item.start.year, item.start.month, item.start.day);
      grouped.putIfAbsent(key, () => []).add(item);
    }

    return Container(
      key: const Key('agenda_list_view'),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusChassis,
        shadows: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      child: grouped.isEmpty
          ? const Text(
              'Nenhum compromisso neste mês.',
              style: TextStyle(
                color: AgendaProTokens.textSecondary,
                fontSize: 13,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                    if (i < entry.value.length - 1) const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 18),
                ],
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

  bool _isConflicting(AgendaOccupancy item, List<AgendaOccupancy> others) {
    for (final candidate in others) {
      if (identical(candidate, item)) continue;
      if (item.start.isBefore(candidate.end) &&
          candidate.start.isBefore(item.end)) {
        return true;
      }
    }
    return false;
  }
}
