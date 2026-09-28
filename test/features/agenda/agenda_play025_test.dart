import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agenda_test_helpers.dart';

/// PLAY 025 — testes funcionais da Agenda MASTER v1.0.
///
/// Cobrem, sem alterar a identidade visual da MASTER REFERENCE congelada:
/// - OPERAÇÃO / LIFE (filtro global de modo sobre a MESMA coleção);
/// - Dia / Mês / Lista (três vistas consumindo a mesma coleção);
/// - calendário sincronizado (seleção de data atualiza Agenda + IA + contador);
/// - ícone triangular proprietário (clique foca a caixa de diálogo da IA).
void main() {
  group('PLAY 025 — Operação / Life (filtro global)', () {
    testWidgets('OPERAÇÃO (padrão) exibe apenas os 3 comerciais da MASTER', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // Comerciais da MASTER presentes.
      expect(
        inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Lançamento Coleção Inverno 2026')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(
          find.text('Jantar de Confraternização – Time Comercial'),
        ),
        findsOneWidget,
      );
      // Pessoais AUSENTES em OPERAÇÃO.
      expect(
        inAgendaDayPanel(find.text('Buscar Ana na escola')),
        findsNothing,
      );
      expect(inAgendaDayPanel(find.text('Academia')), findsNothing);
      expect(inAgendaDayPanel(find.text('Jantar da família')), findsNothing);
      // Contador reflete a coleção filtrada (3 comerciais).
      expect(find.text('3 compromisso(s) neste dia'), findsOneWidget);
    });

    testWidgets('LIFE inclui compromissos pessoais + comerciais', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // Alterna o power mode para LIFE (OPERAÇÃO -> LIFE).
      await tester.tap(find.byKey(const Key('agenda_power_mode_switch')));
      await tester.pumpAndSettle();

      // Comerciais continuam presentes.
      expect(
        inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
        findsOneWidget,
      );
      // Pessoais agora aparecem.
      expect(
        inAgendaDayPanel(find.text('Buscar Ana na escola')),
        findsOneWidget,
      );
      expect(inAgendaDayPanel(find.text('Academia')), findsOneWidget);
      expect(inAgendaDayPanel(find.text('Jantar da família')), findsOneWidget);
    });
  });

  group('PLAY 025 — Dia / Mês / Lista', () {
    testWidgets('modo Dia (padrão) preserva a composição MASTER', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      expect(find.byKey(const Key('agenda_day_details')), findsOneWidget);
    });

    testWidgets('modo Mês exibe o calendário mensal ampliado', (tester) async {
      await pumpAgendaApp(tester, commercialMode: true);

      await tester.tap(find.text('Mês'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agenda_month_view')), findsOneWidget);
      expect(find.byKey(const Key('agenda_month_grid')), findsOneWidget);
    });

    testWidgets('modo Lista exibe a visão cronológica', (tester) async {
      await pumpAgendaApp(tester, commercialMode: true);

      await tester.tap(find.text('Lista'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agenda_list_view')), findsOneWidget);
      // Cards oficiais presentes na lista.
      expect(find.text('Convenção Anual da Alfa Group'), findsOneWidget);
    });
  });

  group('PLAY 025 — Calendário sincronizado (Agenda ⇄ Calendário ⇄ IA)', () {
    testWidgets('selecionar um dia atualiza a AGENDA e o CONTADOR', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // 08/08 tem 3 comerciais.
      expect(find.text('3 compromisso(s) neste dia'), findsOneWidget);

      // Seleciona 09/08 (dia sem comerciais) no calendário.
      await tester.ensureVisible(
        find.byKey(const Key('agenda_day_2026-08-09')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda_day_2026-08-09')));
      await tester.pumpAndSettle();

      // Agenda atualiza: nenhum compromisso comercial em 09/08.
      expect(find.text('Nenhum compromisso neste dia.'), findsOneWidget);
      // Contador do dia atualiza (formato vazio não lista "0 compromisso(s)").
      expect(find.text('3 compromisso(s) neste dia'), findsNothing);
    });
  });

  group('PLAY 025 — Marca do DJ (foco da caixa de pergunta)', () {
    testWidgets('clicar no símbolo foca o campo de pergunta', (tester) async {
      await pumpAgendaApp(tester, commercialMode: true);

      final field = find.byKey(const Key('agenda_query_field'));
      expect(tester.widget<TextField>(field).focusNode?.hasFocus, isNot(true));

      // AJUSTE FINAL: a marca do DJ permanece na faixa compacta e continua
      // sendo o alvo que entrega o foco à caixa de pesquisa.
      await tester.ensureVisible(
        find.byKey(const Key('agenda_quick_ask_mark')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda_quick_ask_mark')));
      await tester.pumpAndSettle();

      final fieldWidget = tester.widget<TextField>(field);
      expect(fieldWidget.focusNode?.hasFocus, isTrue);
    });
  });
}
