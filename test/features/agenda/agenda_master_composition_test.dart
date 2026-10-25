import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/widgets/agenda_top_bar.dart';
import 'package:eventpro/features/agenda/widgets/agenda_upcoming_events_card.dart';
import 'package:eventpro/features/agenda/widgets/agenda_weather_card.dart';

import 'agenda_test_helpers.dart';

/// COMPOSIÇÃO DA AGENDA — REFERÊNCIA APROVADA
/// "Agenda Inteligente em Preto e Dourado" (1584×993).
///
///   TOPO     barra única: marca OPPER PRO + abas + busca + módulos + ação
///   ESQUERDA contexto:    CALENDÁRIO → CLIMA → PRÓXIMOS EVENTOS → LEGENDA
///   DIREITA  foco:        FOLHA DO DIA — caderno preto com argolas douradas
///
/// Estes testes travam a GEOMETRIA e os CONTRATOS dessa composição:
///
///   1. duas colunas LADO A LADO, colunas fechando na mesma linha de base;
///   2. a coluna esquerda é VERTICAL e estreita (contexto), a direita é a
///      protagonista (a folha do dia recebe a maior parte da largura);
///   3. calendário com navegação de mês, ordem Dom→Sáb e células da referência;
///   4. a barra superior é UMA linha e nenhum controle foi removido;
///   5. a resposta da busca flutua abaixo do campo, sem empurrar a barra.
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
    testWidgets('duas colunas preenchem a tela em ${size.width.toInt()}x'
        '${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 25, 9),
        blocks: _fiveBlocks(),
      );

      final calendar = tester.getRect(
        find.byKey(const Key('agenda_smart_module')),
      );
      final weather = tester.getRect(
        find.byKey(const Key('agenda_weather_card')),
      );
      final upcoming = tester.getRect(
        find.byKey(const Key('agenda_upcoming_events')),
      );
      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));

      // COLUNA ESQUERDA — calendário, clima e próximos eventos no MESMO eixo
      // vertical, um abaixo do outro.
      expect(calendar.left, closeTo(upcoming.left, 0.5));
      expect(calendar.width, closeTo(upcoming.width, 0.5));
      expect(
        calendar.bottom,
        lessThanOrEqualTo(weather.top),
        reason: 'o clima fica ABAIXO do calendário',
      );
      expect(
        weather.bottom,
        lessThanOrEqualTo(upcoming.top),
        reason: 'PRÓXIMOS EVENTOS fica ABAIXO do clima',
      );

      // FOLHA DO DIA — coluna DIREITA, nascendo 18px ACIMA do painel do
      // calendário (medida da referência: folha em y119, contexto em y137) e
      // terminando na MESMA linha de base da coluna esquerda, sem faixa morta.
      expect(
        day.left,
        greaterThan(upcoming.right),
        reason: 'a folha do dia fica à DIREITA da coluna de contexto',
      );
      expect(
        calendar.top - day.top,
        closeTo(18.0, 1.0),
        reason: 'a folha nasce acima do painel de contexto (referência)',
      );
      expect(
        (day.bottom - upcoming.bottom).abs(),
        lessThanOrEqualTo(1.0),
        reason: 'as duas colunas fecham na mesma linha de base',
      );

      // A folha é a PROTAGONISTA: recebe a maior parte da largura útil.
      final bodyWidth = day.width + upcoming.width;
      expect(
        day.width / bodyWidth,
        greaterThanOrEqualTo(0.55),
        reason: 'a folha do dia é a protagonista da composição',
      );

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'PRÓXIMOS EVENTOS aproveita o espaço liberado pelo clima e nenhum card '
    'aparece cortado',
    (tester) async {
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
      final weather = tester.getRect(
        find.byKey(const Key('agenda_weather_card')),
      );

      // CLIMA compacto: o refinamento aprovado reduziu o cartão em ~30–40%
      // (a faixa antiga chegava a ~218px nesta janela).
      expect(
        weather.height,
        closeTo(AgendaWeatherCard.compactHeight, 0.5),
        reason: 'o cartão de clima usa a altura compacta aprovada',
      );
      expect(
        weather.height,
        lessThan(AgendaWeatherCard.bandHeight(833) * 0.75),
        reason: 'redução de pelo menos ~25% sobre a faixa anterior',
      );

      // PRÓXIMOS EVENTOS absorve o espaço liberado: mais cards INTEIROS do que
      // os três da referência anterior (onde o terceiro ficava cortado).
      final rows = _upcomingRows(tester)
          .where((rect) => rect.top < upcoming.bottom - 1)
          .toList(growable: false);
      expect(rows.length, greaterThanOrEqualTo(4));

      for (final row in rows) {
        expect(row.height, closeTo(AgendaUpcomingEventsCard.rowHeight, 0.5));
        expect(row.left, greaterThanOrEqualTo(upcoming.left - 0.5));
        expect(row.right, lessThanOrEqualTo(upcoming.right + 0.5));
        // NENHUM card é cortado pelo painel: o rodapé do card cabe inteiro.
        expect(
          row.bottom,
          lessThanOrEqualTo(upcoming.bottom - 11),
          reason: 'card inteiro dentro do painel (sem corte no rodapé)',
        );
      }

      // O bloco cresceu para caber os cards, mas continua subordinado à coluna
      // de contexto: a folha do dia mantém a maior altura.
      expect(
        upcoming.height,
        greaterThan(AgendaUpcomingEventsCard.threeCardsHeight),
        reason: 'o painel aproveita a sobra deixada pelo clima',
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('CALENDÁRIO mantém mês, ordem Dom→Sáb e células da referência', (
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

    final calendar = tester.getRect(
      find.byKey(const Key('agenda_smart_module')),
    );
    final day = tester.getRect(find.byKey(const Key('agenda_day_details')));

    // A coluna de contexto é menor que a folha: o dia é o foco da tela.
    expect(calendar.height, lessThan(day.height));

    // Navegação de mês vive no visor do calendário (nada foi removido).
    for (final key in const [
      'agenda_calendar_previous_month',
      'agenda_calendar_next_month',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    for (final label in const [
      'Dom',
      'Seg',
      'Ter',
      'Qua',
      'Qui',
      'Sex',
      'Sáb',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    // CÉLULAS no passo da referência (coluna estreita, ~47px de lado). A
    // LARGURA é o alvo de toque; a ALTURA segue o passo do mês na janela
    // (5 semanas) e nunca vira torre.
    final cell = tester.getRect(find.byKey(const Key('agenda_day_2026-09-26')));
    expect(cell.width, greaterThanOrEqualTo(44.0));
    expect(cell.height, greaterThanOrEqualTo(36.0));
    expect(cell.height, lessThanOrEqualTo(72.0));

    expect(tester.takeException(), isNull);
  });

  testWidgets('barra superior única: marca, abas, busca, módulos e ação', (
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

    final bar = tester.getRect(find.byType(AgendaTopBar));
    expect(
      bar.height,
      lessThanOrEqualTo(AgendaTopBar.height + 0.5),
      reason: 'em tela larga a faixa é UMA linha',
    );
    expect(
      find.text('INTELIGÊNCIA PARA EVENTOS'),
      findsOneWidget,
      reason: 'assinatura oficial da marca',
    );
    expect(find.byKey(const Key('agenda_brand_wordmark')), findsOneWidget);
    for (final key in const [
      'agenda_view_mode_toggle',
      'agenda_quick_ask',
      'agenda_power_mode_switch',
      'agenda_source_toggle',
      'agenda_new_commitment_button',
      'agenda_operator_avatar',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    for (final label in const ['Dia', 'Semana', 'Mês', 'Lista']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    // A barra comanda a tela acima do corpo.
    final calendar = tester.getRect(
      find.byKey(const Key('agenda_smart_module')),
    );
    expect(bar.bottom, lessThan(calendar.top));

    expect(tester.takeException(), isNull);
  });

  testWidgets('resposta da busca flutua abaixo do campo sem estourar a barra', (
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

    final barBefore = tester.getRect(find.byType(AgendaTopBar));

    await _ask(tester, 'O que tenho amanhã?');

    final response = find.byKey(const Key('agenda_query_response'));
    expect(response, findsOneWidget);
    // A resposta vem da AGENDA REAL (mesmo caminho de leitura do DJ PRO AI).
    final text = tester.widget<Text>(response).data!;
    expect(text, contains('Compromisso 26'));
    expect(text, contains('18:00'));

    // A barra NÃO cresce: a resposta flutua logo abaixo do campo.
    final barAfter = tester.getRect(find.byType(AgendaTopBar));
    expect(barAfter.height, closeTo(barBefore.height, 0.5));

    final responseRect = tester.getRect(response);
    expect(responseRect.top, greaterThanOrEqualTo(barAfter.bottom));
    expect(responseRect.bottom, lessThanOrEqualTo(982));
    expect(find.byKey(const Key('agenda_query_field')), findsOneWidget);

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

      // Os painéis da composição continuam TODOS presentes.
      expect(find.byKey(const Key('agenda_day_details')), findsOneWidget);
      expect(find.byKey(const Key('agenda_smart_module')), findsOneWidget);
      expect(find.byKey(const Key('agenda_upcoming_events')), findsOneWidget);
      expect(find.byKey(const Key('agenda_quick_ask')), findsOneWidget);
      expect(find.text('PRÓXIMOS EVENTOS'), findsOneWidget);

      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));
      final upcoming = tester.getRect(
        find.byKey(const Key('agenda_upcoming_events')),
      );
      final calendar = tester.getRect(
        find.byKey(const Key('agenda_smart_module')),
      );

      if (size.width >= 1100) {
        // Ainda há largura para as duas colunas da referência.
        expect(calendar.left, closeTo(upcoming.left, 0.5));
        expect(day.left, greaterThan(upcoming.right));
      } else {
        // Abaixo do breakpoint a tela empilha e ROLA como uma página: a folha
        // do dia vem primeiro, o contexto (calendário) depois.
        expect(find.byType(SingleChildScrollView), findsWidgets);
        expect(calendar.top, greaterThan(day.top));
      }

      expect(tester.takeException(), isNull);
    });
  }
}
