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
///
/// A lista interna do painel embrulha cada card num `KeyedSubtree` que herda a
/// MESMA chave, então o finder encontra o card duas vezes. Deduplicar pelo
/// retângulo é o que mantém a contagem fiel ao que o usuário vê (antes a
/// duplicação inflava a contagem e mascarava cards faltando).
List<Rect> _upcomingRows(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
    (widget) => widget.key.toString().contains('agenda_upcoming_item'),
  );
  final unique = <String, Rect>{};
  for (var index = 0; index < finder.evaluate().length; index++) {
    final rect = tester.getRect(finder.at(index));
    unique['${rect.top}/${rect.left}/${rect.height}'] = rect;
  }
  final rects = unique.values.toList(growable: false);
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

      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));
      final calendar = tester.getRect(
        find.byKey(const Key('agenda_smart_module')),
      );

      // ── CLIMA — FAIXA PROPORCIONAL DA REFERÊNCIA ──────────────────────
      // Na MASTER VIGENTE (`Mockup da Agenda OPPER PRO.png`, 1586×992) a
      // coluna de contexto vai de y137 a y970 (833px) e o clima ocupa
      // y466→754 (288px) = 34,6%. A faixa é PROPORCIONAL: a asserção antiga
      // exigia 288px absolutos em qualquer janela, o que contradizia a própria
      // regra de composição (a 1512×982 a coluna tem 823px → 284,8px).
      final columnHeight = day.height - 18; // a coluna nasce 18px abaixo da folha
      expect(
        weather.height / columnHeight,
        closeTo(0.346, 0.012),
        reason: 'o clima ocupa a faixa de 34,6% da coluna (referência)',
      );
      expect(
        weather.height,
        lessThanOrEqualTo(AgendaWeatherCard.bandHeight(columnHeight) + 0.5),
        reason: 'a faixa do clima nunca cresce acima da proporção da referência',
      );
      expect(
        weather.bottom,
        lessThanOrEqualTo(upcoming.top),
        reason: 'PRÓXIMOS EVENTOS fica ABAIXO do clima, sem sobreposição',
      );
      expect(
        upcoming.top - weather.bottom,
        closeTo(8.0, 0.5),
        reason: 'o vão clima→próximos eventos é o da referência (8px)',
      );

      // ── PRÓXIMOS EVENTOS — OS TRÊS CARDS DA REFERÊNCIA ────────────────
      // A MASTER mostra TRÊS cards compactos, com as bordas superiores em
      // y802, y856 e y910 — passo de 54px (card 48 + vão 6). Com o card de
      // 58px da composição anterior só dois cabiam no painel de ~207px: este
      // é o defeito de composição que o teste passa a travar.
      final rows = _upcomingRows(tester)
          .where((rect) => rect.top < upcoming.bottom - 1)
          .toList(growable: false);
      expect(rows.length, 3, reason: 'a referência mostra três cards inteiros');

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
      // Passo medido na referência: 54px entre bordas superiores.
      for (var index = 1; index < rows.length; index++) {
        expect(
          rows[index].top - rows[index - 1].top,
          closeTo(
            AgendaUpcomingEventsCard.rowHeight +
                AgendaUpcomingEventsCard.rowGap,
            0.5,
          ),
          reason: 'o passo entre cards é o da referência (48 + 6 = 54px)',
        );
      }

      // O painel entrega o piso dos três cards, sem sobra morta e sem crescer
      // sobre a folha do dia (que continua sendo a protagonista da altura).
      expect(
        upcoming.height,
        greaterThanOrEqualTo(AgendaUpcomingEventsCard.threeCardsHeight),
        reason: 'o painel garante os três cards da referência',
      );
      expect(
        upcoming.height,
        lessThanOrEqualTo(AgendaUpcomingEventsCard.threeCardsHeight + 4),
        reason: 'o painel não desperdiça altura além dos três cards',
      );
      expect(
        upcoming.bottom,
        closeTo(day.bottom, 1.0),
        reason: 'as duas colunas fecham na mesma linha de base',
      );
      expect(
        calendar.top - day.top,
        closeTo(18.0, 1.0),
        reason: 'o calendário mantém o recuo de 18px da referência',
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
    // A referência rotula o modo diário como "Hoje" — o rótulo também existe
    // no atalho "Hoje" da folha, por isso a aba é verificada pela chave.
    for (final key in const [
      'agenda_view_day',
      'agenda_view_week',
      'agenda_view_month',
      'agenda_view_list',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    for (final label in const ['Hoje', 'Semana', 'Mês', 'Lista']) {
      expect(find.text(label), findsWidgets, reason: label);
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
