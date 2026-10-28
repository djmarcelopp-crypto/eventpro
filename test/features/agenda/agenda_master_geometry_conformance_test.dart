import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/widgets/agenda_upcoming_events_card.dart';
import 'package:eventpro/features/agenda/widgets/agenda_weather_card.dart';

import 'agenda_test_helpers.dart';

/// CONFORMIDADE GEOMÉTRICA COM A MASTER VIGENTE
/// `Mockup da Agenda OPPER PRO.png` — 1586×992 (registrada em
/// `docs/referencias-visuais/CONFLITOS.md`, C-04).
///
/// Este teste NÃO compara pixels: ele mede a geometria renderizada e confronta
/// com as coordenadas MEDIDAS na master. É a prova estrutural que sustenta o
/// golden de tela inteira (`visual_play021_ref_master_goldens_test.dart`) — se
/// alguém re-baselinar o PNG por conveniência, a geometria continua travada.
///
/// Medidas da master (px, origem no canto superior esquerdo):
///
/// | elemento            | master                    |
/// |---------------------|---------------------------|
/// | coluna de contexto  | x32→466 · y137→970        |
/// | CALENDÁRIO          | y138→454                  |
/// | CLIMA               | y466→760 (34,6% da coluna)|
/// | PRÓXIMOS EVENTOS    | y763→970 (≈207px)         |
/// | cards               | y802, y856, y910 (passo 54)|
/// | FOLHA DO DIA        | y119→970, ~65% da largura |
AgendaBlock _block(String id, int day) => AgendaBlock(
  id: id,
  title: 'Compromisso $day',
  start: DateTime(2026, 9, day, 18),
  end: DateTime(2026, 9, day, 20),
  createdAt: DateTime(2026, 9, 1),
  updatedAt: DateTime(2026, 9, 1),
);

/// Cinco compromissos futuros: a master mostra TRÊS cards e a lista rola por
/// dentro com os demais. Usar mais do que três é proposital — prova que o
/// painel não cresce nem corta card ao receber uma agenda cheia.
List<AgendaBlock> _weekBlocks() => [
  for (var day = 26; day <= 30; day++) _block('g$day', day),
];

/// Retângulos únicos dos cards visíveis (o `KeyedSubtree` da lista herda a
/// mesma chave do card; deduplicar evita contar o mesmo card duas vezes).
List<Rect> _cards(WidgetTester tester) {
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

void main() {
  testWidgets(
    'a tela renderizada reproduz a geometria medida na MASTER VIGENTE',
    (tester) async {
      // A master tem exatamente este tamanho: a comparação é 1:1.
      tester.view.physicalSize = const Size(1586, 992);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 25, 9),
        blocks: _weekBlocks(),
      );
      await tester.pumpAndSettle();

      final page = tester.getRect(find.byType(Scaffold));
      expect(page.width, 1586);
      expect(page.height, 992);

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

      // ── COLUNA DE CONTEXTO ────────────────────────────────────────────
      // Master: x32→466 (434px de 1586 = 27,4%) e y137→970.
      expect(calendar.left, closeTo(32, 2));
      expect(calendar.right, closeTo(466, 2));
      expect(calendar.width / page.width, closeTo(0.274, 0.01));

      // ── FOLHA DO DIA — PROTAGONISTA ───────────────────────────────────
      // Master: nasce em y119 (18px acima do calendário) e fecha em y970,
      // a MESMA linha de base da coluna de contexto.
      expect(day.top, closeTo(119, 2));
      expect(day.bottom, closeTo(970, 2));
      expect(upcoming.bottom, closeTo(970, 2));
      expect(calendar.top - day.top, closeTo(18, 1));
      expect(
        day.width / page.width,
        greaterThanOrEqualTo(0.6),
        reason: 'a folha do dia recebe a maior parte da largura útil',
      );
      expect(day.left, greaterThan(calendar.right));

      // ── CALENDÁRIO → CLIMA → PRÓXIMOS EVENTOS (ordem e vãos) ──────────
      expect(calendar.bottom, lessThan(weather.top));
      expect(weather.bottom, lessThan(upcoming.top));
      expect(upcoming.top - weather.bottom, closeTo(8, 0.5));
      expect(weather.top - calendar.bottom, closeTo(8, 0.5));

      // ── CLIMA: 34,6% DA COLUNA (y466→760 na master) ───────────────────
      final columnHeight = day.height - 18;
      expect(
        weather.height / columnHeight,
        closeTo(0.346, 0.012),
        reason: 'faixa do clima medida na master (288/833)',
      );
      expect(
        weather.height,
        lessThanOrEqualTo(AgendaWeatherCard.bandHeight(columnHeight) + 0.5),
      );

      // ── PRÓXIMOS EVENTOS: TRÊS CARDS, PASSO 54px ──────────────────────
      final cards = _cards(tester);
      expect(cards.length, 3, reason: 'a master mostra exatamente três cards');
      for (final card in cards) {
        expect(card.height, closeTo(48, 0.5));
        expect(card.left, greaterThanOrEqualTo(upcoming.left));
        expect(card.right, lessThanOrEqualTo(upcoming.right));
        expect(
          card.bottom,
          lessThanOrEqualTo(upcoming.bottom - 11),
          reason: 'nenhum card é cortado pelo rodapé do painel',
        );
      }
      for (var index = 1; index < cards.length; index++) {
        expect(
          cards[index].top - cards[index - 1].top,
          closeTo(54, 0.5),
          reason: 'passo medido na master: 802 → 856 → 910',
        );
      }

      // Comparação direta com as coordenadas da master (±3px).
      expect(cards.first.top, closeTo(802, 3));
      expect(cards.last.top, closeTo(910, 3));
      expect(
        upcoming.height,
        greaterThanOrEqualTo(AgendaUpcomingEventsCard.threeCardsHeight),
      );
      expect(upcoming.top, closeTo(763, 3));
      expect(weather.top, closeTo(466, 3));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a composição não degrada em janelas vizinhas (1280 a 1920)', (
    tester,
  ) async {
    for (final size in const [
      Size(1280, 800),
      Size(1440, 900),
      Size(1512, 982),
      Size(1600, 1000),
      Size(1728, 1117),
      Size(1920, 1200),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 25, 9),
        blocks: _weekBlocks(),
      );
      await tester.pumpAndSettle();

      final upcoming = tester.getRect(
        find.byKey(const Key('agenda_upcoming_events')),
      );
      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));
      final cards = _cards(tester);
      final page = tester.getRect(find.byType(Scaffold));

      // Em toda janela wide: nenhum card cortado, coluna fechando na mesma
      // linha de base e cards de 48px. O NÚMERO de cards segue a altura
      // disponível — três a partir da referência (≥1512×982), 1–2 em janelas
      // menores (limite documentado: a master é 1586×992).
      expect(cards, isNotEmpty);
      for (final card in cards) {
        expect(card.height, closeTo(48, 0.5));
        if (upcoming.bottom <= page.height) {
          expect(
            card.bottom,
            lessThanOrEqualTo(upcoming.bottom - 11),
            reason: 'card inteiro dentro do painel',
          );
        }
      }
      if (upcoming.bottom <= page.height) {
        expect(
          upcoming.bottom,
          closeTo(day.bottom, 1.0),
          reason: 'as duas colunas fecham na mesma linha de base',
        );
      }
      if (size.width >= 1512 && size.height >= 960) {
        expect(
          cards.length,
          greaterThanOrEqualTo(3),
          reason: 'bloco de referência em ${size.width.toInt()}x'
              '${size.height.toInt()}',
        );
      }
      expect(tester.takeException(), isNull);
    }
  });
}
