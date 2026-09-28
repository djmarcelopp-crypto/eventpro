import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/providers/agendapro_view_state_provider.dart';

import 'agenda_test_helpers.dart';

/// CRIAÇÃO DE EVENTO PELA AGENDA — fluxo REAL do botão "+ Novo Evento".
///
/// Cobre os cenários obrigatórios da homologação:
///   1. criar um compromisso para HOJE;
///   2. criar um compromisso para AMANHÃ;
///   3. os dois aparecem na Agenda (e em PRÓXIMOS EVENTOS);
///   4. a seleção de data continua funcionando (a Agenda foca o dia criado);
///   5. o formulário abre e o Salvar realmente executa (persiste no
///      repositório).
///
/// O dia do compromisso é escolhido DENTRO do calendário do picker (não é
/// aceito o default), de modo que o teste reproduz o gesto do usuário.
void main() {
  final now = DateTime.now();
  // Meia-noite: garante que qualquer compromisso criado "hoje" conte como
  // PRÓXIMO, independentemente da hora em que a suíte roda.
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);

  testWidgets(
    'cria para HOJE e para AMANHÃ pelo fluxo real: os dois persistem, aparecem '
    'na Agenda do Dia e em PRÓXIMOS EVENTOS',
    (tester) async {
      tester.view.physicalSize = const Size(1512, 982);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final container = await pumpAgendaApp(tester, today: today);

      // ── 1) HOJE ──────────────────────────────────────────────────────────
      await tester.tap(find.byKey(const Key('agenda_new_commitment_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('agenda_block_form_scroll')),
        findsOneWidget,
        reason: 'o formulário de criação precisa ABRIR',
      );

      await fillAgendaBlockForm(
        tester,
        title: 'Evento de hoje',
        startDay: today,
        endDay: today,
      );
      await tapAgendaSaveButton(tester);

      expect(
        find.text('Bloqueio criado com sucesso'),
        findsOneWidget,
        reason: 'o Salvar precisa EXECUTAR e confirmar',
      );
      expect(
        inAgendaDayPanel(find.text('Evento de hoje')),
        findsOneWidget,
        reason: 'o compromisso criado aparece NA AGENDA DO DIA',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('agenda_upcoming_events')),
          matching: find.text('Evento de hoje'),
        ),
        findsWidgets,
        reason: 'PRÓXIMOS EVENTOS passa a refletir o compromisso criado',
      );

      // ── 2) AMANHÃ ────────────────────────────────────────────────────────
      await tester.tap(find.byKey(const Key('agenda_new_commitment_button')));
      await tester.pumpAndSettle();
      await fillAgendaBlockForm(
        tester,
        title: 'Evento de amanhã',
        startDay: tomorrow,
        endDay: tomorrow,
      );
      await tapAgendaSaveButton(tester);

      // 3) A criação foca o DIA do compromisso: a Agenda abre em AMANHÃ e o
      // compromisso está lá — a seleção de data continua funcionando.
      expect(
        container.read(agendaproViewStateProvider).selectedDay,
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day),
        reason: 'a Agenda foca a data do compromisso criado',
      );
      expect(
        inAgendaDayPanel(find.text('Evento de amanhã')),
        findsOneWidget,
      );
      expect(inAgendaDayPanel(find.text('Evento de hoje')), findsNothing);

      // Ambos persistiram no repositório (nenhuma criação é só visual).
      final blocks = container.read(agendaBlocksProvider).value ?? const [];
      expect(blocks.map((b) => b.title), containsAll(<String>['Evento de hoje', 'Evento de amanhã']));
      final saved = blocks.firstWhere((b) => b.title == 'Evento de amanhã');
      expect(saved.start.year, tomorrow.year);
      expect(saved.start.month, tomorrow.month);
      expect(saved.start.day, tomorrow.day);

      // 4) Voltar para HOJE reexibe o primeiro compromisso (seleção de data).
      await tester.tap(find.byKey(const Key('agenda_today_button')));
      await tester.pumpAndSettle();
      expect(inAgendaDayPanel(find.text('Evento de hoje')), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compromisso LIFE criado com a tela em OPERAÇÃO continua VISÍVEL '
    '(não fica gravado e invisível)',
    (tester) async {
      tester.view.physicalSize = const Size(1512, 982);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final container = await pumpAgendaApp(tester, today: today);
      // A Agenda abre em OPERAÇÃO (somente comerciais).
      expect(
        container.read(agendaproViewStateProvider).scope,
        AgendaScope.commercial,
      );

      await tester.tap(find.byKey(const Key('agenda_new_commitment_button')));
      await tester.pumpAndSettle();
      // Escopo LIFE escolhido NO FORMULÁRIO (como no uso real).
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('agenda_block_scope_selector')),
          matching: find.text('LIFE'),
        ),
      );
      await tester.pumpAndSettle();
      await fillAgendaBlockForm(
        tester,
        title: 'Aniversário da família',
        startDay: today,
        endDay: today,
      );
      await tapAgendaSaveButton(tester);

      // Persistiu como pessoal…
      final saved = (container.read(agendaBlocksProvider).value ?? const [])
          .firstWhere((b) => b.title == 'Aniversário da família');
      expect(saved.scope, AgendaOccupancyScope.personal);
      // …e está VISÍVEL: a Agenda acompanha o escopo salvo (OPERACÃO ocultaria
      // o compromisso pessoal e a criação pareceria ter falhado).
      expect(
        container.read(agendaproViewStateProvider).scope,
        AgendaScope.life,
      );
      expect(
        inAgendaDayPanel(find.text('Aniversário da família')),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
