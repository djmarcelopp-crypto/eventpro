import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/widgets/agenda_day_sheet.dart';

import 'agenda_test_helpers.dart';

/// AGENDA DO DIA como FOLHA/TIMELINE PREMIUM — apresentação INTERNA do painel.
///
/// Estes testes travam o COMPORTAMENTO da folha (não o desenho pixel a pixel):
///   1. dia livre continua sendo uma folha (régua + aviso + ação), nunca um
///      card vazio;
///   2. um compromisso ocupa a faixa do SEU horário;
///   3. vários compromissos aparecem distribuídos, cada um na sua faixa;
///   4. compromissos em horário fora do dia útil EXPANDEM a janela da régua;
///   5. sobrepostos ficam LADO A LADO (lanes) e continuam marcados CONFLITO;
///   6. clicar no bloco abre o detalhe existente;
///   7. janelas menor e maximizada não estouram.
///
/// Nada aqui toca banco, providers de negócio, contratos, financeiro, Próximos
/// Eventos, Calendário ou DJ PRO AI — só a apresentação da AGENDA DO DIA.
AgendaBlock _block(
  String id,
  String title,
  DateTime start,
  Duration duration, {
  String? notes,
}) => AgendaBlock(
  id: id,
  title: title,
  notes: notes,
  start: start,
  end: start.add(duration),
  createdAt: DateTime(2026, 9, 1),
  updatedAt: DateTime(2026, 9, 1),
);

final _day = DateTime(2026, 9, 26);

Future<void> _pump(
  WidgetTester tester, {
  List<AgendaBlock> blocks = const [],
  Size size = const Size(1512, 982),
  DateTime? now,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await pumpAgendaApp(
    tester,
    today: now ?? DateTime(2026, 9, 26, 8),
    blocks: blocks,
    settleAfterPump: true,
  );
}

Rect _blockRect(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(Key('agenda_occupancy_item_block-$id')));

double _hourRuleY(WidgetTester tester, int hour) =>
    tester.getRect(find.byKey(Key('agenda_sheet_hour_$hour'))).center.dy;

void main() {
  group('folha do dia — dia LIVRE', () {
    testWidgets(
      '0 compromissos: a folha continua uma folha, não um card vazio',
      (tester) async {
        await _pump(tester);

        // A régua do dia de operação está desenhada (estrutura, não vazio)…
        for (final hour in const [9, 12, 15, 19]) {
          expect(
            find.byKey(Key('agenda_sheet_hour_$hour')),
            findsOneWidget,
            reason: 'a régua de $hour:00 faz parte da folha',
          );
        }
        // …o dia livre é dito com todas as letras (overline da folha)…
        expect(find.text('DIA LIVRE'), findsOneWidget);
        // …e a ação de criar continua disponível.
        expect(find.text('Adicionar compromisso'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('linha AGORA só aparece quando o dia exibido é hoje', (
      tester,
    ) async {
      // O relógio cai DENTRO da janela da folha → a linha do agora existe.
      await _pump(
        tester,
        now: DateTime(2026, 9, 26, 14),
        blocks: [
          _block(
            'e1',
            'MONTAGEM DE PALCO',
            DateTime(2026, 9, 26, 12),
            const Duration(hours: 4),
          ),
        ],
      );
      expect(find.byKey(const Key('agenda_sheet_now_rule')), findsOneWidget);
      // Fora da janela (dia livre, relógio fora do dia de operação) não há
      // linha: a folha não inventa um "agora" que não está na régua.
      await _pump(tester, now: DateTime(2026, 9, 26, 5));
      expect(find.byKey(const Key('agenda_sheet_now_rule')), findsNothing);
    });

    testWidgets('0 compromissos: a grade PREENCHE a altura do painel', (
      tester,
    ) async {
      await _pump(tester);
      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));
      final first = _hourRuleY(tester, 9);
      final last = _hourRuleY(tester, 19);
      // A régua vai do começo ao fim da folha: nada de área morta no painel.
      expect(first - day.top, lessThan(day.height * 0.35));
      expect(day.bottom - last, lessThan(day.height * 0.35));
    });
  });

  group('folha do dia — compromissos na faixa do horário', () {
    testWidgets('1 compromisso ocupa o SEU horário (18:00–22:00)', (
      tester,
    ) async {
      await _pump(
        tester,
        blocks: [
          _block(
            'e1',
            'ANIVERSÁRIO CLEYTON E MEÚRI',
            DateTime(2026, 9, 26, 18),
            const Duration(hours: 4),
            notes: 'Open Cooler',
          ),
        ],
      );

      final rect = _blockRect(tester, 'e1');
      expect(rect.top, closeTo(_hourRuleY(tester, 18), 1.0));
      // 4 horas de faixa: a altura é proporcional (mesma escala da régua).
      final hourPixels = _hourRuleY(tester, 19) - _hourRuleY(tester, 18);
      expect(rect.height, closeTo(hourPixels * 4, 2.0));
      expect(
        inAgendaDayPanel(find.text('ANIVERSÁRIO CLEYTON E MEÚRI')),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('vários compromissos: cada um na sua faixa, em ordem', (
      tester,
    ) async {
      await _pump(
        tester,
        blocks: [
          _block(
            'e1',
            'MONTAGEM DE PALCO',
            DateTime(2026, 9, 26, 8),
            const Duration(hours: 2),
          ),
          _block(
            'e2',
            'REUNIÃO COM CLIENTE',
            DateTime(2026, 9, 26, 11),
            const Duration(hours: 1, minutes: 30),
          ),
          _block(
            'e3',
            'LEILÃO ZEBU',
            DateTime(2026, 9, 26, 14),
            const Duration(hours: 4),
          ),
          _block(
            'e4',
            'ANIVERSÁRIO',
            DateTime(2026, 9, 26, 19),
            const Duration(hours: 4),
          ),
        ],
      );

      final r1 = _blockRect(tester, 'e1');
      final r2 = _blockRect(tester, 'e2');
      final r3 = _blockRect(tester, 'e3');
      final r4 = _blockRect(tester, 'e4');

      // Cada bloco começa na linha do SEU horário.
      expect(r1.top, closeTo(_hourRuleY(tester, 8), 1.0));
      expect(r2.top, closeTo(_hourRuleY(tester, 11), 1.0));
      expect(r3.top, closeTo(_hourRuleY(tester, 14), 1.0));
      expect(r4.top, closeTo(_hourRuleY(tester, 19), 1.0));
      // Nenhum se sobrepõe na vertical e todos cabem na folha.
      expect(r1.bottom, lessThanOrEqualTo(r2.top + 0.5));
      expect(r2.bottom, lessThanOrEqualTo(r3.top + 0.5));
      expect(r3.bottom, lessThanOrEqualTo(r4.top + 0.5));
      final day = tester.getRect(find.byKey(const Key('agenda_day_details')));
      expect(r4.bottom, lessThanOrEqualTo(day.bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'compromisso em horário fora do dia útil EXPANDE a janela da régua',
      (tester) async {
        await _pump(
          tester,
          blocks: [
            _block(
              'cedo',
              'BUSCA NA ESCOLA',
              DateTime(2026, 9, 26, 6, 30),
              const Duration(hours: 1),
            ),
          ],
        );

        // A régua acompanha o horário real (07:00 aparece) e o bloco fica na
        // faixa das 06:30 — a folha nunca esconde um compromisso.
        expect(find.byKey(const Key('agenda_sheet_hour_7')), findsOneWidget);
        final rect = _blockRect(tester, 'cedo');
        final y7 = _hourRuleY(tester, 7);
        final y8 = _hourRuleY(tester, 8);
        expect(rect.top, closeTo(y7 - (y8 - y7) / 2, 2.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('folha do dia — sobreposição', () {
    testWidgets('compromissos que se cruzam ficam LADO A LADO e com CONFLITO', (
      tester,
    ) async {
      await _pump(
        tester,
        blocks: [
          _block(
            'e1',
            'CASAMENTO CASA PETRA',
            DateTime(2026, 9, 26, 18),
            const Duration(hours: 5),
          ),
          _block(
            'e2',
            'SOM DJ UFMS',
            DateTime(2026, 9, 26, 18, 30),
            const Duration(hours: 4),
          ),
        ],
      );

      final r1 = _blockRect(tester, 'e1');
      final r2 = _blockRect(tester, 'e2');

      // Mesma faixa de horário → lado a lado (nunca um por cima do outro).
      expect(r2.left, greaterThanOrEqualTo(r1.right - 0.5));
      // Nenhum dos dois foi empurrado para longe do seu horário real: o
      // segundo começa 30 min depois do primeiro, na escala da própria régua.
      final halfHour = (_hourRuleY(tester, 19) - _hourRuleY(tester, 18)) / 2;
      expect(r1.top, closeTo(_hourRuleY(tester, 18), 1.0));
      expect(r2.top, closeTo(_hourRuleY(tester, 18) + halfHour, 2.0));
      // Cada metade da largura útil (2 lanes).
      expect(r1.width, closeTo(r2.width, 1.0));
      // O conflito continua IDENTIFICADO na folha.
      expect(inAgendaDayPanel(find.text('CONFLITO')), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('folha do dia — interação e janelas', () {
    testWidgets('clicar no bloco abre o detalhe existente', (tester) async {
      await _pump(
        tester,
        blocks: [
          _block(
            'e1',
            'MONTAGEM DE PALCO',
            DateTime(2026, 9, 26, 14),
            const Duration(hours: 2),
          ),
        ],
      );

      await tester.tap(
        inAgendaDayPanel(
          find.byKey(const Key('agenda_occupancy_item_block-e1')),
        ),
      );
      await tester.pumpAndSettle();

      // O modal de detalhes (PLAY 024) é o MESMO de antes.
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
      expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
    });

    for (final size in const [
      Size(1280, 800),
      Size(1512, 982),
      Size(1920, 1200),
    ]) {
      testWidgets(
        'janela ${size.width.toInt()}x${size.height.toInt()}: folha íntegra, '
        'sem estouro',
        (tester) async {
          await _pump(
            tester,
            size: size,
            blocks: [
              _block(
                'e1',
                'MONTAGEM DE PALCO',
                DateTime(2026, 9, 26, 8),
                const Duration(hours: 2),
                notes: 'Equipe A',
              ),
              _block(
                'e2',
                'LEILÃO ZEBU',
                DateTime(2026, 9, 26, 14),
                const Duration(hours: 4),
              ),
              _block(
                'e3',
                'ANIVERSÁRIO',
                DateTime(2026, 9, 26, 19),
                const Duration(hours: 4),
                notes: 'Open Cooler',
              ),
            ],
          );

          final day = tester.getRect(
            find.byKey(const Key('agenda_day_details')),
          );
          for (final id in const ['e1', 'e2', 'e3']) {
            final rect = _blockRect(tester, id);
            expect(rect.left, greaterThanOrEqualTo(day.left - 0.5));
            expect(rect.right, lessThanOrEqualTo(day.right + 0.5));
            expect(rect.top, greaterThanOrEqualTo(day.top - 0.5));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('geometria da folha (unidade)', () {
    AgendaOccupancy occ(String id, DateTime start, Duration d) =>
        AgendaOccupancy(
          id: id,
          kind: AgendaOccupancyKind.block,
          title: id,
          start: start,
          end: start.add(d),
        );

    test('dia livre abre a janela de operação (08–22)', () {
      final layout = AgendaDaySheetLayout.compute(
        items: const [],
        day: _day,
        availableHeight: 400,
      );
      expect(layout.firstHour, AgendaDaySheet.baseFirstHour);
      expect(layout.lastHour, AgendaDaySheet.baseLastHour);
      expect(layout.scrolls, isFalse);
      expect(layout.totalHeight, 400);
      expect(layout.blocks, isEmpty);
    });

    test('a escala PREENCHE a altura disponível', () {
      final layout = AgendaDaySheetLayout.compute(
        items: [occ('a', DateTime(2026, 9, 26, 10), const Duration(hours: 1))],
        day: _day,
        availableHeight: 360,
      );
      final span = (layout.lastHour - layout.firstHour) * 60;
      expect(layout.pixelsPerMinute * span, closeTo(360, 0.001));
      // Um compromisso NO MEIO do dia útil não encolhe a janela para 3h.
      expect(
        layout.lastHour - layout.firstHour,
        greaterThanOrEqualTo(AgendaDaySheet.minWindowHours),
      );
    });

    test('sobrepostos recebem lanes distintas; solitário usa a lane toda', () {
      final layout = AgendaDaySheetLayout.compute(
        items: [
          occ('a', DateTime(2026, 9, 26, 18), const Duration(hours: 3)),
          occ('b', DateTime(2026, 9, 26, 19), const Duration(hours: 2)),
          occ('c', DateTime(2026, 9, 26, 9), const Duration(hours: 1)),
        ],
        day: _day,
        availableHeight: 400,
      );
      final a = layout.blocks.firstWhere((b) => b.occupancy.id == 'a');
      final b = layout.blocks.firstWhere((b) => b.occupancy.id == 'b');
      final c = layout.blocks.firstWhere((b) => b.occupancy.id == 'c');
      expect(a.laneCount, 2);
      expect(b.laneCount, 2);
      expect(a.lane, isNot(b.lane));
      // O compromisso isolado da manhã não perde largura por causa do conflito
      // da noite.
      expect(c.laneCount, 1);
    });

    test('compromisso que cruza a meia-noite termina no fim da folha', () {
      final layout = AgendaDaySheetLayout.compute(
        items: [
          occ('noite', DateTime(2026, 9, 26, 23), const Duration(hours: 5)),
        ],
        day: _day,
        availableHeight: 400,
      );
      expect(layout.lastHour, 24);
      final block = layout.blocks.single;
      expect(block.top + block.height, lessThanOrEqualTo(400.5));
    });
  });
}
