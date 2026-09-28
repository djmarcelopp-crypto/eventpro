import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agendapro_view_state_provider.dart';

import 'agenda_test_helpers.dart';

/// AGENDA — DATA INICIAL + NAVEGAÇÃO POR DATA.
///
/// A Agenda abre SEMPRE na data atual do sistema (nunca no primeiro/último
/// compromisso, na próxima data com evento, nem na última data visitada) e a
/// seleção só muda por ação EXPLÍCITA do usuário: clique num dia do calendário
/// ou no botão "Hoje".
///
/// O relógio é fixado via `today:` para o cenário ser determinístico.
final _today = DateTime(2026, 9, 25);
final _fixedToday = DateTime(2026, 9, 25, 10);

AgendaBlock _block({
  required String id,
  required String title,
  required DateTime start,
  DateTime? end,
}) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end ?? start.add(const Duration(hours: 3)),
    createdAt: DateTime(2026, 9, 1),
    updatedAt: DateTime(2026, 9, 1),
  );
}

/// Compromisso NO DIA DE HOJE (25/09) e outro em data futura (28/09).
final _todayEvent = _block(
  id: 'blk-hoje',
  title: 'Casamento de Wania & Kayque',
  start: DateTime(2026, 9, 25, 18),
);
final _futureEvent = _block(
  id: 'blk-futuro',
  title: 'Evento de outro dia',
  start: DateTime(2026, 9, 28, 18),
);

void main() {
  group('§1 — Data inicial', () {
    testWidgets('abre na DATA ATUAL do sistema, não no primeiro compromisso', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      final state = container.read(agendaproViewStateProvider);
      expect(
        state.selectedDay,
        _today,
        reason: 'a seleção inicial é o dia de hoje',
      );
      expect(
        state.visibleMonth,
        DateTime(2026, 9),
        reason: 'o calendário abre no mês corrente',
      );
    });

    testWidgets('NÃO ancora no primeiro dado real (comportamento antigo)', (
      tester,
    ) async {
      // O único dado cadastrado está em 28/09. Antes, a Agenda abria nele.
      final container = await pumpAgendaApp(
        tester,
        blocks: [_futureEvent],
        today: _fixedToday,
      );

      final state = container.read(agendaproViewStateProvider);
      expect(state.selectedDay, _today);
      expect(
        state.selectedDay,
        isNot(DateTime(2026, 9, 28)),
        reason: 'abrir no primeiro evento cadastrado é proibido',
      );
      // E a Agenda do Dia confirma o dia de hoje, vazio.
      expect(find.text('Nenhum compromisso neste dia.'), findsOneWidget);
      expect(inAgendaDayPanel(find.text('Evento de outro dia')), findsNothing);
    });

    testWidgets('mostra os compromissos DE HOJE ao abrir', (tester) async {
      await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      // Data longa do dia selecionado (25/09/2026 é sexta-feira).
      expect(find.text('Sexta-feira, 25 de setembro de 2026'), findsOneWidget);
      expect(find.text('1 compromisso(s) neste dia'), findsOneWidget);
      expect(
        inAgendaDayPanel(find.text('Casamento de Wania & Kayque')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Evento de outro dia')),
        findsNothing,
        reason: 'compromisso de outro dia não pertence à Agenda do Dia',
      );
    });
  });

  group('§3/§4 — Clique no calendário navega a própria Agenda', () {
    testWidgets('clicar num dia atualiza a data selecionada', (tester) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      final day28 = find.byKey(const Key('agenda_day_2026-09-28'));
      await tester.ensureVisible(day28);
      await tester.pumpAndSettle();
      await tester.tap(day28);
      await tester.pumpAndSettle();

      expect(
        container.read(agendaproViewStateProvider).selectedDay,
        DateTime(2026, 9, 28),
      );
    });

    testWidgets('clicar num dia mostra os compromissos DAQUELA data', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      final day28 = find.byKey(const Key('agenda_day_2026-09-28'));
      await tester.ensureVisible(day28);
      await tester.pumpAndSettle();
      await tester.tap(day28);
      await tester.pumpAndSettle();

      // A Agenda do Dia acompanha a seleção (o painel passa a listar o dia
      // clicado). O cabeçalho continua ancorado em HOJE — a data hero é a
      // assinatura da tela e não muda com a seleção (PLAY 022).
      expect(inAgendaDayPanel(find.text('Evento de outro dia')), findsOneWidget);
      expect(find.text('Sexta-feira, 25 de setembro de 2026'), findsOneWidget);
      expect(
        inAgendaDayPanel(find.text('Casamento de Wania & Kayque')),
        findsNothing,
      );
    });

    testWidgets('clicar num dia VAZIO mostra a mensagem de dia sem eventos', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [_todayEvent],
        today: _fixedToday,
      );

      final day28 = find.byKey(const Key('agenda_day_2026-09-28'));
      await tester.ensureVisible(day28);
      await tester.pumpAndSettle();
      await tester.tap(day28);
      await tester.pumpAndSettle();

      expect(find.text('Nenhum compromisso neste dia.'), findsOneWidget);
      // Cabeçalho estável em HOJE mesmo após navegar para outro dia.
      expect(find.text('Sexta-feira, 25 de setembro de 2026'), findsOneWidget);
    });

    testWidgets('NÃO abre nova tela — a própria Agenda é atualizada', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      final day28 = find.byKey(const Key('agenda_day_2026-09-28'));
      await tester.ensureVisible(day28);
      await tester.pumpAndSettle();
      await tester.tap(day28);
      await tester.pumpAndSettle();

      // Continua na MESMA tela (painel da Agenda do Dia + calendário
      // presentes), sem rota nova.
      expect(find.byKey(const Key('agenda_day_details')), findsOneWidget);
      expect(find.byKey(const Key('agenda_calendar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('§6 — Botão "Hoje"', () {
    testWidgets('volta para hoje depois de selecionar outro dia', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      final day28 = find.byKey(const Key('agenda_day_2026-09-28'));
      await tester.ensureVisible(day28);
      await tester.pumpAndSettle();
      await tester.tap(day28);
      await tester.pumpAndSettle();
      expect(
        container.read(agendaproViewStateProvider).selectedDay,
        DateTime(2026, 9, 28),
      );

      final todayButton = find.byKey(const Key('agenda_today_button'));
      await tester.ensureVisible(todayButton);
      await tester.pumpAndSettle();
      await tester.tap(todayButton);
      await tester.pumpAndSettle();

      expect(
        container.read(agendaproViewStateProvider).selectedDay,
        _today,
      );
      expect(find.text('Sexta-feira, 25 de setembro de 2026'), findsOneWidget);
    });

    testWidgets('funciona mesmo depois de navegar para OUTRO MÊS', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_todayEvent],
        today: _fixedToday,
      );

      // Avança dois meses no calendário.
      await tester.tap(find.byKey(const Key('agenda_next_month_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda_next_month_button')));
      await tester.pumpAndSettle();
      expect(
        container.read(agendaproViewStateProvider).visibleMonth,
        DateTime(2026, 11),
      );

      final todayButton = find.byKey(const Key('agenda_today_button'));
      await tester.ensureVisible(todayButton);
      await tester.pumpAndSettle();
      await tester.tap(todayButton);
      await tester.pumpAndSettle();

      final state = container.read(agendaproViewStateProvider);
      expect(state.selectedDay, _today);
      expect(
        state.visibleMonth,
        DateTime(2026, 9),
        reason: 'o calendário volta para o mês de hoje',
      );
    });
  });

  group('§5 — Clique no compromisso abre o detalhe EXISTENTE', () {
    testWidgets('abre o painel de detalhes já existente, sem tela nova', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [_todayEvent],
        today: _fixedToday,
      );

      final card = inAgendaDayPanel(find.text('Casamento de Wania & Kayque'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      // O detalhe REUTILIZADO (bottom-sheet do PLAY 024) abre sobre a Agenda.
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
      expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
      expect(find.byKey(const Key('agenda_day_details')), findsOneWidget);
    });
  });

  group('§7 — Navegação entre meses', () {
    testWidgets('mudar de mês NÃO altera arbitrariamente a data selecionada', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_todayEvent],
        today: _fixedToday,
      );

      await tester.tap(find.byKey(const Key('agenda_previous_month_button')));
      await tester.pumpAndSettle();

      final state = container.read(agendaproViewStateProvider);
      expect(
        state.visibleMonth,
        DateTime(2026, 8),
        reason: 'o calendário muda de mês',
      );
      expect(
        state.selectedDay,
        _today,
        reason: 'a data selecionada permanece a mesma',
      );
    });
  });

  group('§2 — Próximos Eventos não altera a data principal', () {
    testWidgets('o bloco existe, lista o próximo compromisso e não move a seleção', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_todayEvent, _futureEvent],
        today: _fixedToday,
      );

      // O bloco PRÓXIMOS EVENTOS EXISTE na Agenda (coluna direita, abaixo do
      // calendário) e mostra o compromisso futuro real. Ler o bloco não pode
      // alterar a data principal: nada além do calendário e do botão "Hoje"
      // move a seleção.
      expect(find.text('PRÓXIMOS EVENTOS'), findsOneWidget);
      expect(find.byKey(const Key('agenda_upcoming_events')), findsOneWidget);
      expect(find.text('Evento de outro dia'), findsOneWidget);
      expect(
        container.read(agendaproViewStateProvider).selectedDay,
        _today,
      );
    });
  });
}
