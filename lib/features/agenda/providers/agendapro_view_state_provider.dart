import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../demo/agendapro_demo_scenario.dart';
import '../models/agenda_occupancy.dart';
import '../widgets/agenda_view_mode_toggle.dart';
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
  bool _anchoredFromData = false;

  /// True quando a data inicial já foi ancorada (08/08 no modo MASTER, ou do
  /// primeiro dado real no ambiente não-comercial).
  bool get isAnchoredFromData => _anchoredFromData;

  @override
  AgendaProViewState build() {
    final day = _anchorDate();
    // Em ambiente COMMERCIAL (MASTER), o dia inicial já é a data congelada —
    // não precisa ancorar a partir dos dados reais.
    _anchoredFromData = ref.read(agendaCommercialModeProvider);
    return AgendaProViewState(
      scope: AgendaScope.commercial,
      viewMode: AgendaViewMode.day,
      today: day,
      visibleMonth: DateTime(day.year, day.month),
      selectedDay: day,
    );
  }

  /// Ancora o dia/mês inicial a partir do PRIMEIRO dado real disponível
  /// (PLAY 022). Usado em ambiente não-comercial (testes de dados reais),
  /// onde a Agenda deve abrir no primeiro compromisso — nunca no relógio do
  /// sistema. Chamado pela tela a cada build; no-op após ancorar.
  void anchorFromData(List<AgendaOccupancy> data) {
    if (_anchoredFromData) return;
    if (data.isEmpty) return;
    final base = data.first.start;
    state = state.copyWith(
      selectedDay: DateTime(base.year, base.month, base.day),
      visibleMonth: DateTime(base.year, base.month),
    );
    _anchoredFromData = true;
  }

  DateTime _anchorDate() {
    if (ref.read(agendaCommercialModeProvider)) {
      return commercialReferenceDate;
    }
    return DateTime.now();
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

  void selectDay(DateTime day) {
    state = state.copyWith(
      selectedDay: DateTime(day.year, day.month, day.day),
    );
  }

  /// PLAY CORREÇÃO §3 — ajusta o mês visível (calendário/vista mensal) sem
  /// alterar o dia selecionado. Usado ao focar a data de um novo compromisso.
  void setVisibleMonth(DateTime month) {
    state = state.copyWith(visibleMonth: DateTime(month.year, month.month));
  }
}
