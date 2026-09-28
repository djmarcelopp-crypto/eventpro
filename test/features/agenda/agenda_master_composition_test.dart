import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/widgets/agenda_quick_ask_bar.dart';
import 'package:eventpro/features/agenda/widgets/agenda_pro_header.dart';
import 'package:eventpro/features/agenda/widgets/agenda_upcoming_events_card.dart';

import 'agenda_test_helpers.dart';

/// Composição da Agenda OPPERAI — DOIS GRANDES EIXOS (recomposição homologada):
///
///   ESQUERDA   AGENDA DO DIA (topo)  +  PRÓXIMOS EVENTOS (base)
///   DIREITA    CALENDÁRIO grande (topo)  +  PESQUISA RÁPIDA da Agenda (base)
///
/// Estes testes travam a GEOMETRIA dessa composição, não a implementação:
///
///   1. cada eixo é VERTICAL (o segundo bloco fica abaixo do primeiro);
///   2. os dois eixos são LADO A LADO (nada empilhado na vertical da tela);
///   3. as DUAS colunas terminam na MESMA linha de base — não sobra vazio em
///      nenhuma delas (era o vazio preto abaixo da Agenda do Dia);
///   4. o CALENDÁRIO é protagonista (células grandes e painel com a maior
///      parte da coluna direita);
///   5. a pesquisa rápida é uma faixa COMPACTA de uma linha no rodapé (AJUSTE
///      FINAL DA AGENDA) e cresce só o suficiente para a resposta — o DJ PRO AI
///      completo vive na tela própria, não na Agenda.
AgendaBlock _block(String id, String title, DateTime start) => AgendaBlock(
  id: id,
  title: title,
  start: start,
  end: start.add(const Duration(hours: 2)),
  createdAt: DateTime(2026, 9, 1),
  updatedAt: DateTime(2026, 9, 1),
);

List<AgendaBlock> _fiveBlocks() => [
  for (var day = 26; day <= 30; day++)
    _block('b$day', 'Compromisso $day', DateTime(2026, 9, day, 18)),
];

/// Linhas de PRÓXIMOS EVENTOS realmente construídas, na ordem vertical.
List<Rect> _upcomingRows(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
    (widget) => widget.key.toString().contains('agenda_upcoming_item'),
  );
  final rects = <Rect>[
    for (var index = 0; index < finder.evaluate().length; index++)
      tester.getRect(finder.at(index)),
  ];
  rects.sort((a, b) => a.top.compareTo(b.top));
  return rects;
}

/// Pergunta à IA pela MESMA porta do produto: campo + ENTER (não há botão).
Future<void> _ask(WidgetTester tester, String phrase) async {
  final field = find.byKey(const Key('agenda_query_field'));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, phrase);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [
    Size(1512, 982),
    Size(1600, 1000),
    Size(1728, 1117),
    Size(1920, 1200),
  ]) {
    testWidgets(
      'dois eixos preenchem a tela em ${size.width.toInt()}x'
      '${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await pumpAgendaApp(
          tester,
          today: DateTime(2026, 9, 25, 9),
          blocks: _fiveBlocks(),
        );

        final day = tester.getRect(
          find.byKey(const Key('agenda_day_details')),
        );
        final upcoming = tester.getRect(
          find.byKey(const Key('agenda_upcoming_events')),
        );
        final calendar = tester.getRect(
          find.byKey(const Key('agenda_smart_module')),
        );
        final ai = tester.getRect(find.byType(AgendaQuickAskBar));

        // EIXO ESQUERDO — AGENDA DO DIA (topo) sobre PRÓXIMOS EVENTOS (base),
        // exatamente na mesma coluna.
        expect(day.left, closeTo(upcoming.left, 0.5));
        expect(day.width, closeTo(upcoming.width, 0.5));
        expect(
          day.bottom,
          lessThanOrEqualTo(upcoming.top),
          reason: 'PRÓXIMOS EVENTOS fica ABAIXO da Agenda do Dia',
        );

        // EIXO DIREITO — CALENDÁRIO (topo) sobre DJ PRO AI (base), na mesma
        // coluna, com a MESMA largura.
        expect(calendar.left, closeTo(ai.left, 0.5));
        expect(
          calendar.width,
          closeTo(ai.width, 0.5),
          reason: 'calendário e IA compartilham o eixo direito',
        );
        expect(
          calendar.bottom,
          lessThanOrEqualTo(ai.top),
          reason: 'a IA fica ABAIXO do calendário',
        );

        // Os dois eixos são LADO A LADO: a esquerda termina antes de a direita
        // começar (composição, não empilhamento).
        expect(
          day.right,
          lessThan(calendar.left),
          reason: 'dois eixos lado a lado',
        );

        // As DUAS colunas fecham na MESMA linha de base: nenhuma delas deixa
        // sobra vertical (era o vazio abaixo da Agenda do Dia).
        expect(
          (upcoming.bottom - ai.bottom).abs(),
          lessThanOrEqualTo(1.0),
          reason: 'as duas colunas preenchem a vertical (sem área vazia)',
        );

        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('PRÓXIMOS EVENTOS preenche a base esquerda com cards compactos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1512, 982);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAgendaApp(
      tester,
      today: DateTime(2026, 9, 25, 9),
      blocks: _fiveBlocks(),
    );

    final upcoming = tester.getRect(
      find.byKey(const Key('agenda_upcoming_events')),
    );
    final rows = _upcomingRows(tester).take(3).toList();

    // Os TRÊS cards compactos da MASTER cabem INTEIROS no painel: os cards são
    // SEMPRE compactos ([rowHeight]) — o bloco não cresce nem dilata os cards.
    expect(rows, hasLength(3));
    for (final row in rows) {
      expect(row.height, closeTo(AgendaUpcomingEventsCard.rowHeight, 0.5));
      expect(row.left, greaterThanOrEqualTo(upcoming.left - 0.5));
      expect(row.right, lessThanOrEqualTo(upcoming.right + 0.5));
    }
    expect(rows.last.bottom, lessThanOrEqualTo(upcoming.bottom - 9.0));

    // ALTURA LIMITADA: o bloco secundário nunca passa dos três cards compactos.
    expect(
      upcoming.height,
      lessThanOrEqualTo(AgendaUpcomingEventsCard.threeCardsHeight + 0.5),
      reason: 'PRÓXIMOS EVENTOS não pode crescer e roubar altura do dia',
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'coluna esquerda: AGENDA DO DIA ~65% e PRÓXIMOS EVENTOS limitado mesmo '
    'em janela ALTA (a sobra é do bloco principal)',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 25, 9),
        blocks: _fiveBlocks(),
      );

      final day = tester.getRect(
        find.byKey(const Key('agenda_day_details')),
      );
      final upcoming = tester.getRect(
        find.byKey(const Key('agenda_upcoming_events')),
      );

      // O bloco secundário continua LIMITADO a três cards compactos...
      expect(
        upcoming.height,
        lessThanOrEqualTo(AgendaUpcomingEventsCard.threeCardsHeight + 0.5),
        reason: 'PRÓXIMOS EVENTOS não cresce com a janela',
      );
      // ...e todo o resto é da Agenda do Dia (bloco principal, ≥65%).
      expect(
        day.height / (day.height + upcoming.height),
        greaterThanOrEqualTo(0.64),
        reason: 'AGENDA DO DIA é o bloco principal da coluna esquerda',
      );
      // Nada estoura e as duas colunas continuam fechando na mesma linha base.
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('CALENDÁRIO é protagonista: painel alto e células grandes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1512, 982);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAgendaApp(
      tester,
      today: DateTime(2026, 9, 25, 9),
      blocks: _fiveBlocks(),
    );

    final column = tester.getRect(
      find.byKey(const Key('agenda_intelligent_section')),
    );
    final calendar = tester.getRect(
      find.byKey(const Key('agenda_smart_module')),
    );
    final ai = tester.getRect(find.byType(AgendaQuickAskBar));

    // O calendário domina a coluna de controle (a IA fica com a faixa de
    // serviço) — nunca um mini-widget.
    expect(
      calendar.height / column.height,
      greaterThanOrEqualTo(0.6),
      reason: 'o calendário ocupa a maior parte do eixo direito',
    );
    expect(calendar.height, greaterThan(ai.height));

    // CÉLULAS grandes: largura derivada da trilha do grid, altura do orçamento
    // vertical da coluna — na referência a célula é de ~66px.
    final cell = tester.getRect(find.byKey(const Key('agenda_day_2026-09-26')));
    expect(cell.width, greaterThanOrEqualTo(64.0));
    expect(cell.height, greaterThanOrEqualTo(60.0));

    // Navegação de mês e ordem Dom→Sáb continuam no painel (nada removido).
    for (final key in const [
      'agenda_calendar_previous_month',
      'agenda_calendar_next_month',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    for (final label in const ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    expect(tester.takeException(), isNull);
  });

  testWidgets('pesquisa rápida é uma faixa COMPACTA e discreta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1512, 982);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAgendaApp(
      tester,
      today: DateTime(2026, 9, 25, 9),
      blocks: _fiveBlocks(),
    );

    final quickAsk = tester.getRect(find.byType(AgendaQuickAskBar));
    // AJUSTE FINAL DA AGENDA — a faixa deixou de ser uma área de conversa: é
    // UMA linha (campo + marca), sem avatar, saudação, voz ou resposta aberta.
    expect(
      quickAsk.height,
      lessThanOrEqualTo(AgendaQuickAskBar.barHeight + 0.5),
      reason: 'a pesquisa rápida é uma faixa de uma linha, nunca um card',
    );
    expect(
      quickAsk.height,
      greaterThanOrEqualTo(AgendaQuickAskBar.barHeight - 0.5),
      reason: 'a faixa reservada é exatamente a altura natural do campo',
    );

    // O campo vive DENTRO da faixa — nada cortado.
    final field = tester.getRect(find.byKey(const Key('agenda_query_field')));
    expect(field.top, greaterThanOrEqualTo(quickAsk.top - 0.5));
    expect(field.bottom, lessThanOrEqualTo(quickAsk.bottom + 0.5));

    // A identidade do DJ permanece (marca discreta) e o rótulo/saudação do card
    // antigo NÃO existem mais na Agenda.
    expect(find.byKey(const Key('agenda_quick_ask_mark')), findsOneWidget);
    expect(find.byKey(const Key('agenda_intelligence_label')), findsNothing);
    expect(find.byKey(const Key('agenda_intelligence_greeting')), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('resposta não é cortada: a faixa cresce e a coluna rola', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1512, 982);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAgendaApp(
      tester,
      today: DateTime(2026, 9, 25, 9),
      blocks: _fiveBlocks(),
    );

    final aiBefore = tester.getRect(find.byType(AgendaQuickAskBar));

    await _ask(tester, 'O que tenho amanhã?');

    final response = find.byKey(const Key('agenda_query_response'));
    expect(response, findsOneWidget);
    // A resposta vem da AGENDA REAL (mesmo caminho de leitura do DJ PRO AI):
    // o compromisso do dia seguinte, com o horário. A faixa é CURTA por
    // desenho — um único evento não repete a data que o usuário já citou.
    expect(tester.widget<Text>(response).data, contains('Compromisso 26'));
    expect(tester.widget<Text>(response).data, contains('18:00'));

    final aiAfter = tester.getRect(find.byType(AgendaQuickAskBar));
    expect(
      aiAfter.height,
      greaterThan(aiBefore.height),
      reason: 'a faixa CRESCE para caber a resposta',
    );

    // A resposta inteira fica dentro da faixa e o campo continua acessível.
    final responseRect = tester.getRect(response);
    expect(responseRect.top, greaterThanOrEqualTo(aiAfter.top - 0.5));
    expect(responseRect.bottom, lessThanOrEqualTo(aiAfter.bottom + 0.5));
    expect(find.byKey(const Key('agenda_query_field')), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('cabeçalho compacto: duas faixas de controles nos dois lados', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpAgendaApp(
      tester,
      today: DateTime(2026, 9, 25, 9),
      blocks: _fiveBlocks(),
    );

    final header = tester.getRect(find.byType(AgendaProHeader));
    // A MASTER fecha o cabeçalho em ~145px; a implementação fica em ~104px
    // porque a referência reserva duas faixas de respiro maiores. O teto trava
    // qualquer regressão que volte a quebrar o cluster em várias linhas (era
    // 176px quando os controles quebravam em duas linhas dentro da terceira).
    expect(header.height, lessThanOrEqualTo(140));

    // Todos os controles continuam presentes — nada foi removido.
    for (final key in const [
      'agenda_source_toggle',
      'agenda_view_mode_toggle',
      'agenda_power_mode_switch',
      'agenda_new_commitment_button',
      'agenda_today_button',
      'agenda_previous_month_button',
      'agenda_next_month_button',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }

    // Os modos ficam na faixa de assinatura (acima) e a data + navegação na
    // faixa seguinte, como na referência.
    final powerSwitch = tester.getRect(
      find.byKey(const Key('agenda_power_mode_switch')),
    );
    final todayButton = tester.getRect(
      find.byKey(const Key('agenda_today_button')),
    );
    expect(powerSwitch.bottom, lessThanOrEqualTo(todayButton.top));

    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(1280, 800), Size(1024, 768)]) {
    testWidgets('janela menor ${size.width.toInt()}x${size.height.toInt()} '
        'mantém a composição sem estourar', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 25, 9),
        blocks: _fiveBlocks(),
      );

      // Os QUATRO painéis da composição continuam presentes e no eixo certo.
      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));
      final upcoming = tester.getRect(
        find.byKey(const Key('agenda_upcoming_events')),
      );
      final calendar = tester.getRect(
        find.byKey(const Key('agenda_smart_module')),
      );
      final ai = tester.getRect(find.byType(AgendaQuickAskBar));

      expect(day.left, closeTo(upcoming.left, 0.5));
      expect(calendar.left, closeTo(ai.left, 0.5));
      expect(day.right, lessThan(calendar.left));
      expect(find.text('PRÓXIMOS EVENTOS'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  }
}
