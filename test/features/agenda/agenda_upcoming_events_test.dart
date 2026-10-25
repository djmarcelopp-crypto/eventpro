import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/providers/agendapro_view_state_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_upcoming_events.dart';
import 'package:eventpro/features/agenda/widgets/agenda_view_mode_toggle.dart';

import 'agenda_test_helpers.dart';

/// MASTER REFERENCE da Agenda OPPER PRO — bloco PRÓXIMOS EVENTOS.
///
/// Composição obrigatória (dois eixos):
///   ESQUERDA   AGENDA DO DIA → PRÓXIMOS EVENTOS
///   DIREITA    CALENDÁRIO grande → DJ PRO AI completa
/// com dados SOMENTE reais (nunca o cenário demonstrativo), em ordem
/// cronológica, sem mover a data principal da Agenda.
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

AgendaOccupancy _occupancy({
  required String id,
  required String title,
  required DateTime start,
  AgendaOccupancyKind kind = AgendaOccupancyKind.confirmed,
}) {
  return AgendaOccupancy(
    id: id,
    kind: kind,
    title: title,
    start: start,
    end: start.add(const Duration(hours: 3)),
  );
}

/// Superfície larga (duas colunas, como no desktop) para que a composição
/// MASTER seja exercitada de verdade e os três blocos caibam na tela.
Future<ProviderContainer> _pumpWideAgenda(
  WidgetTester tester, {
  List<AgendaBlock> blocks = const [],
  bool commercialMode = false,
}) async {
  tester.view.physicalSize = const Size(1500, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  return pumpAgendaApp(
    tester,
    blocks: blocks,
    today: commercialMode ? null : _fixedToday,
    commercialMode: commercialMode,
  );
}

void main() {
  group('§A — Seleção pura dos próximos eventos', () {
    test('inclui apenas a partir de [from] e ordena cronologicamente', () {
      final selected = AgendaUpcomingEvents.select([
        _occupancy(id: 'c', title: 'Depois', start: DateTime(2026, 10, 5, 20)),
        _occupancy(id: 'a', title: 'Antes', start: DateTime(2026, 9, 20)),
        _occupancy(id: 'b', title: 'Próximo', start: DateTime(2026, 9, 28)),
      ], from: _today);

      expect(selected.map((o) => o.id).toList(), ['b', 'c']);
    });

    test('respeita o limite discreto e devolve lista imutável', () {
      final selected = AgendaUpcomingEvents.select(
        [
          for (var day = 1; day <= 9; day++)
            _occupancy(
              id: 'e$day',
              title: 'Evento $day',
              start: DateTime(2026, 10, day),
            ),
        ],
        from: _today,
        limit: 5,
      );

      expect(selected, hasLength(5));
      expect(selected.first.id, 'e1');
      expect(
        () => selected.add(
          _occupancy(id: 'x', title: 'x', start: DateTime(2026, 11, 1)),
        ),
        throwsUnsupportedError,
      );
    });

    test('sem compromissos futuros devolve lista vazia', () {
      final selected = AgendaUpcomingEvents.select([
        _occupancy(id: 'p', title: 'Passado', start: DateTime(2026, 9, 1)),
      ], from: _today);

      expect(selected, isEmpty);
    });
  });

  group('§B — Bloco na composição da Agenda', () {
    testWidgets('existe na coluna ESQUERDA, abaixo do calendário e do clima', (
      tester,
    ) async {
      await _pumpWideAgenda(
        tester,
        blocks: [
          _block(
            id: 'blk-futuro',
            title: 'Evento de outro dia',
            start: DateTime(2026, 9, 28, 18),
          ),
        ],
      );

      expect(find.text('PRÓXIMOS EVENTOS'), findsOneWidget);
      expect(find.byKey(const Key('agenda_upcoming_events')), findsOneWidget);

      // Referência aprovada: calеndário → clima → PRÓXIMOS EVENTOS na MESMA
      // coluna esquerda; a folha do dia ocupa a direita.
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

      expect(
        calendar.left,
        closeTo(upcoming.left, 0.5),
        reason: 'Próximos Eventos compartilha a coluna do calendário',
      );
      expect(
        calendar.width,
        closeTo(upcoming.width, 0.5),
        reason: 'Próximos Eventos tem a largura da coluna esquerda',
      );
      expect(
        calendar.bottom,
        lessThanOrEqualTo(weather.top),
        reason: 'o clima fica ABAIXO do calendário',
      );
      expect(
        weather.bottom,
        lessThanOrEqualTo(upcoming.top),
        reason: 'Próximos Eventos fica ABAIXO do clima',
      );
      expect(
        upcoming.right,
        lessThan(day.left),
        reason: 'a folha do dia fica no eixo DIREITO',
      );
    });

    testWidgets('lista os compromissos futuros reais em ordem cronológica', (
      tester,
    ) async {
      await _pumpWideAgenda(
        tester,
        blocks: [
          _block(
            id: 'blk-out',
            title: 'Evento de outubro',
            start: DateTime(2026, 10, 5, 20),
          ),
          _block(
            id: 'blk-set',
            title: 'Evento de setembro',
            start: DateTime(2026, 9, 28, 18),
          ),
        ],
      );

      final setembroY = tester.getTopLeft(find.text('Evento de setembro')).dy;
      final outubroY = tester.getTopLeft(find.text('Evento de outubro')).dy;

      expect(setembroY, lessThan(outubroY));
    });

    testWidgets(
      'sem dados reais o bloco não inventa: mostra a linha discreta',
      (tester) async {
        // Fonte REAL (default de produção) sem nenhum compromisso no banco: o
        // bloco permanece na composição, mas com a linha discreta — nunca com
        // dados fictícios.
        await _pumpWideAgenda(tester);

        expect(find.byKey(const Key('agenda_upcoming_events')), findsOneWidget);
        expect(find.byKey(const Key('agenda_upcoming_empty')), findsOneWidget);
        expect(find.text('Nenhum evento futuro.'), findsOneWidget);
      },
    );

    testWidgets('no modo MASTER o bloco segue a fonte ativa, como a tela', (
      tester,
    ) async {
      // Modo MASTER ligado DE PROPÓSITO no header: a tela inteira passa a
      // exibir o cenário de demonstração e o bloco acompanha — coerente com a
      // Agenda do Dia (não é dado inventado sem aviso; é a demo explícita).
      await _pumpWideAgenda(tester, commercialMode: true);

      expect(
        find.descendant(
          of: find.byKey(const Key('agenda_upcoming_events')),
          matching: find.text('Lançamento Coleção Inverno 2026'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('na fonte REAL o bloco NÃO mistura a demonstração', (
      tester,
    ) async {
      // Fonte REAL com um único compromisso persistido: o bloco mostra o dado
      // real e nenhuma das 3 referências da demonstração.
      await _pumpWideAgenda(
        tester,
        blocks: [
          _block(
            id: 'blk-futuro',
            title: 'Evento de outro dia',
            start: DateTime(2026, 9, 28, 18),
          ),
        ],
      );

      final upcoming = find.byKey(const Key('agenda_upcoming_events'));
      expect(
        find.descendant(
          of: upcoming,
          matching: find.text('Evento de outro dia'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: upcoming,
          matching: find.text('Convenção Anual da Alfa Group'),
        ),
        findsNothing,
        reason: 'a demonstração nunca entra na fonte REAL',
      );
    });

    testWidgets('clicar num próximo evento abre o detalhe existente', (
      tester,
    ) async {
      await _pumpWideAgenda(
        tester,
        blocks: [
          _block(
            id: 'blk-futuro',
            title: 'Evento de outro dia',
            start: DateTime(2026, 9, 28, 18),
          ),
        ],
      );

      final item = find.byKey(
        const Key('agenda_upcoming_item_block-blk-futuro'),
      );
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();

      // Reusa o modal de detalhe JÁ existente (PLAY 024) — tela nova nenhuma.
      expect(find.byKey(const Key('agenda_modal_edit')), findsOneWidget);
    });

    testWidgets('"Ver todos →" usa o modo LISTA que já existe', (tester) async {
      final container = await _pumpWideAgenda(
        tester,
        blocks: [
          _block(
            id: 'blk-futuro',
            title: 'Evento de outro dia',
            start: DateTime(2026, 9, 28, 18),
          ),
        ],
      );

      final viewAll = find.byKey(const Key('agenda_upcoming_view_all'));
      await tester.ensureVisible(viewAll);
      await tester.pumpAndSettle();
      await tester.tap(viewAll);
      await tester.pumpAndSettle();

      expect(
        container.read(agendaproViewStateProvider).viewMode,
        AgendaViewMode.list,
      );
    });

    testWidgets('o bloco não altera a data selecionada ao ser lido', (
      tester,
    ) async {
      final container = await _pumpWideAgenda(
        tester,
        blocks: [
          _block(
            id: 'blk-futuro',
            title: 'Evento de outro dia',
            start: DateTime(2026, 9, 28, 18),
          ),
        ],
      );

      expect(find.text('PRÓXIMOS EVENTOS'), findsOneWidget);
      expect(container.read(agendaproViewStateProvider).selectedDay, _today);
    });
  });

  group('§C — Composição sem overflow em janela real', () {
    for (final size in const [Size(1280, 800), Size(1600, 1000)]) {
      testWidgets('renderiza limpo em ${size.width.toInt()}x'
          '${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await pumpAgendaApp(
          tester,
          blocks: [
            for (var day = 26; day <= 30; day++)
              _block(
                id: 'blk-$day',
                title: 'Compromisso $day',
                start: DateTime(2026, 9, day, 18),
              ),
          ],
          today: _fixedToday,
        );

        // Os QUATRO painéis da composição coexistem, sem estourar layout.
        // O quarto deixou de ser o card de conversa do DJ PRO AI e passou a ser
        // a faixa compacta de pesquisa rápida da Agenda (AJUSTE FINAL).
        expect(find.byKey(const Key('agenda_day_details')), findsOneWidget);
        expect(find.byKey(const Key('agenda_calendar')), findsOneWidget);
        expect(find.byKey(const Key('agenda_upcoming_events')), findsOneWidget);
        expect(find.byKey(const Key('agenda_quick_ask')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
