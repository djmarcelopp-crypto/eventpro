import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../demo/agendapro_demo_scenario.dart';
import '../models/agenda_occupancy.dart';
import '../widgets/agenda_view_mode_toggle.dart';
import 'agenda_block_clock_provider.dart';
import 'agendapro_demo_provider.dart';

/// PLAY 025 — Modo de exibição da Agenda.
///
/// - [AgendaScope.commercial] (OPERAÇÃO): somente compromissos comerciais
///   (casamento, evento, contrato, produção, orçamento). Ocultar os pessoais.
/// - [AgendaScope.life] (LIFE): agenda completa — empresa + vida pessoal.
enum AgendaScope { commercial, life }

/// PLAY 025 — Estado central único da AgendaPRO.
///
/// Centraliza TODA a lógica de exibição da Agenda para que Agenda, Calendário,
/// IA, contadores e indicadores consumam a MESMA coleção e o MESMO estado,
/// eliminando duplicação de lógica entre camadas.
class AgendaProViewState {
  const AgendaProViewState({
    required this.scope,
    required this.viewMode,
    required this.today,
    required this.visibleMonth,
    required this.selectedDay,
  });

  final AgendaScope scope;
  final AgendaViewMode viewMode;

  /// Data de referência do cabeçalho "HOJE" — imutável durante a navegação.
  final DateTime today;

  /// Mês visualizado pelo calendário (controlado pelas setas).
  final DateTime visibleMonth;

  /// Dia de foco da Agenda (alterado pela seleção de célula no calendário).
  final DateTime selectedDay;

  AgendaProViewState copyWith({
    AgendaScope? scope,
    AgendaViewMode? viewMode,
    DateTime? today,
    DateTime? visibleMonth,
    DateTime? selectedDay,
  }) {
    return AgendaProViewState(
      scope: scope ?? this.scope,
      viewMode: viewMode ?? this.viewMode,
      today: today ?? this.today,
      visibleMonth: visibleMonth ?? this.visibleMonth,
      selectedDay: selectedDay ?? this.selectedDay,
    );
  }
}

/// Coleção completa do cenário (comerciais + pessoais). A AgendaPRO usa esta
/// ÚNICA coleção; o modo (scope) apenas a filtra no provider central.
final agendaproFullOccupanciesProvider = Provider<List<AgendaOccupancy>>((ref) {
  if (ref.watch(agendaCommercialModeProvider)) {
    return AgendaproDemoScenario.build(commercialReferenceDate);
  }
  return const [];
});

/// PLAY 025 — Estado central da AgendaPRO. Notifier que centraliza filtro de
/// modo (OPERAÇÃO/LIFE), modo de vista (Dia/Mês/Lista) e seleção de data, e
/// derivs a coleção ÚNICA filtrada consumida por Agenda, Calendário e IA.
final agendaproViewStateProvider =
    NotifierProvider<AgendaproViewStateNotifier, AgendaProViewState>(
      AgendaproViewStateNotifier.new,
    );

class AgendaproViewStateNotifier extends Notifier<AgendaProViewState> {
  @override
  AgendaProViewState build() {
    // A Agenda SEMPRE abre na DATA ATUAL do sistema — nunca no primeiro/último
    // compromisso, na próxima data com evento, nem na última data visitada.
    // A seleção só muda por ação EXPLÍCITA do usuário: clique num dia do
    // calendário ou no botão "Hoje".
    final day = _today();
    return AgendaProViewState(
      scope: AgendaScope.commercial,
      viewMode: AgendaViewMode.day,
      today: day,
      visibleMonth: DateTime(day.year, day.month),
      // Data civil canônica (sem hora), igual a [selectDay]/[selectToday].
      selectedDay: DateTime(day.year, day.month, day.day),
    );
  }

  /// Relógio injetável da feature: em produção devolve `DateTime.now()`
  /// (data atual do sistema), nos testes pode ser fixado para determinismo.
  DateTime _today() => ref.read(agendaBlockClockProvider)();

  /// DATA ATUAL do sistema (botão "Hoje"). Devolve a seleção ao dia de hoje —
  /// inclusive depois de o usuário navegar para outro mês/data — e posiciona o
  /// calendário no mês corrente. Não altera compromissos, banco ou regras: é
  /// somente navegação de estado.
  void selectToday() {
    final day = _today();
    state = state.copyWith(
      selectedDay: DateTime(day.year, day.month, day.day),
      visibleMonth: DateTime(day.year, day.month),
    );
  }

  /// Coleção ÚNICA filtrada pelo modo ativo (OPERAÇÃO x LIFE).
  ///
  /// Operação: somente comerciais. Life: comerciais + pessoais. Consumida de
  /// forma idêntica por Agenda, Calendário, contadores, indicadores e IA.
  List<AgendaOccupancy> occupanciesFor(AgendaScope scope) {
    final all = ref.read(agendaproFullOccupanciesProvider);
    if (scope == AgendaScope.life) {
      return all;
    }
    return all
        .where((o) => o.scope == AgendaOccupancyScope.commercial)
        .toList(growable: false);
  }

  void setScope(AgendaScope scope) {
    state = state.copyWith(scope: scope);
  }

  void setViewMode(AgendaViewMode mode) {
    state = state.copyWith(viewMode: mode);
  }

  void changeMonth(int offset) {
    final current = state.visibleMonth;
    state = state.copyWith(
      visibleMonth: DateTime(current.year, current.month + offset),
    );
  }

  /// Navegação da ABA SEMANA: desloca a semana exibida em [offset] semanas,
  /// mantendo o mesmo dia da semana em foco — o padrão de qualquer agenda.
  /// Não mexe em dados nem em scope: é só posição de calendário.
  void changeWeek(int offset) {
    final current = state.selectedDay;
    final next = current.add(Duration(days: 7 * offset));
    state = state.copyWith(
      selectedDay: DateTime(next.year, next.month, next.day),
      visibleMonth: DateTime(next.year, next.month),
    );
  }

  /// Seleção explícita de um dia no calendário. Fixa a data selecionada E
  /// posiciona o calendário no MÊS daquele dia — clicar num dia de outro mês
  /// exibido no grid navega junto (§9).
  void selectDay(DateTime day) {
    state = state.copyWith(
      selectedDay: DateTime(day.year, day.month, day.day),
      visibleMonth: DateTime(day.year, day.month),
    );
  }

  /// PLAY CORREÇÃO §3 — ajusta o mês visível (calendário/vista mensal) sem
  /// alterar o dia selecionado. Usado ao focar a data de um novo compromisso.
  void setVisibleMonth(DateTime month) {
    state = state.copyWith(visibleMonth: DateTime(month.year, month.month));
  }
}
