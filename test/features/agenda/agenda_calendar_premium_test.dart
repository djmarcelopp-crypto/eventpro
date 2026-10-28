import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/agendapro_tokens.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agendapro_view_state_provider.dart';

import 'agenda_test_helpers.dart';

/// AJUSTE PREMIUM — AGENDA / CALENDÁRIO.
///
/// §1 ordem oficial DOMINGO → SÁBADO (fonte única) · §4 células confortáveis
/// com TETO · §7 dia selecionado com contorno DOURADO · §9 clique em dia de
/// outro mês navega o calendário · §10 data longa com "de" antes do ano.
///
/// "Hoje" fixado em 08/08/2026 (sábado) — agosto/2026 começa num sábado, um
/// caso ideal para provar o alinhamento domingo-first.
final _today = DateTime(2026, 8, 8, 10);

const _weekLabels = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];

AgendaBlock _block({
  required String id,
  required String title,
  required DateTime start,
}) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: start.add(const Duration(hours: 2)),
    createdAt: DateTime(2026, 8, 1),
    updatedAt: DateTime(2026, 8, 1),
  );
}

void main() {
  group('§1 — Ordem oficial da semana (DOMINGO → SÁBADO)', () {
    testWidgets('cabeçalho do calendário segue Dom→Sáb, nunca Seg→Dom', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(tester, today: _today);

      final calendar = find.byKey(const Key('agenda_calendar'));
      double xOf(String label) => tester
          .getCenter(find.descendant(of: calendar, matching: find.text(label)))
          .dx;

      // Cada rótulo existe e a ordem horizontal é a oficial.
      for (final label in _weekLabels) {
        expect(
          find.descendant(of: calendar, matching: find.text(label)),
          findsOneWidget,
          reason: 'rótulo "$label" presente no cabeçalho do calendário',
        );
      }
      for (var i = 1; i < _weekLabels.length; i++) {
        expect(
          xOf(_weekLabels[i - 1]),
          lessThan(xOf(_weekLabels[i])),
          reason:
              '"${_weekLabels[i - 1]}" deve vir à ESQUERDA de '
              '"${_weekLabels[i]}"',
        );
      }
      expect(xOf('Dom'), lessThan(xOf('Seg')));
    });

    testWidgets('a primeira célula do mês é um DOMINGO', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(tester, today: _today);

      // Agosto/2026 domingo-first começa em 26/07/2026 (domingo).
      expect(find.byKey(const Key('agenda_day_2026-07-26')), findsOneWidget);
      // Com segunda-first o grid começaria em 27/07 e teria 06/09 na última
      // célula — este é o discriminante exato entre os dois alinhamentos.
      expect(find.byKey(const Key('agenda_day_2026-09-06')), findsNothing);
      expect(find.byKey(const Key('agenda_day_2026-09-05')), findsOneWidget);
    });

    testWidgets('modo Mês também usa Dom→Sáb', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(tester, commercialMode: true);

      await tester.tap(find.text('Mês'));
      await tester.pumpAndSettle();

      final view = find.byKey(const Key('agenda_month_view'));
      expect(view, findsOneWidget);

      double xOf(String label) => tester
          .getCenter(find.descendant(of: view, matching: find.text(label)))
          .dx;

      for (final label in _weekLabels) {
        expect(
          find.descendant(of: view, matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(xOf('Dom'), lessThan(xOf('Qua')));
      expect(xOf('Qua'), lessThan(xOf('Sáb')));
    });
  });

  group('§4 — Células confortáveis e COM TETO', () {
    // RECOMPOSIÇÃO (referência "Agenda Inteligente em Preto e Dourado"): o
    // calendário vive na COLUNA ESQUERDA (contexto), com ~392px de largura —
    // a célula fica com ~47px de lado, o mesmo passo da referência. O teto
    // continua existindo para a célula não virar torre em janelas altas.
    testWidgets('célula do dia é confortável e quase quadrada em tela larga', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(tester, today: _today);

      final cell = tester.getSize(
        find.byKey(const Key('agenda_day_2026-08-08')),
      );
      // Legível e confortável de tocar (acima do alvo mínimo de 44px).
      expect(cell.height, greaterThanOrEqualTo(44.0));
      expect(cell.width, greaterThanOrEqualTo(44.0));
      // TETO DE DESENHO: a célula nunca estica na vertical.
      expect(cell.height, lessThanOrEqualTo(150.0));
      expect(cell.height / cell.width, lessThanOrEqualTo(1.6));
    });

    testWidgets('em tela estreita a célula NÃO vira torre', (tester) async {
      // Abaixo de 700px a Agenda usa a composição própria do celular (grade
      // 08:00–22:00), que não tem a célula do calendário mensal. Esta
      // verificação é da grade MENSAL, então usa a menor janela em que ela
      // existe: 900px — estreita o bastante para o grid encolher.
      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(tester, today: _today);

      final cell = tester.getSize(
        find.byKey(const Key('agenda_day_2026-08-08')),
      );
      // Sem o teto, um childAspectRatio daria ~97px de altura aqui.
      expect(cell.height, lessThanOrEqualTo(112.0));
      // A altura acompanha a LARGURA da trilha (quase quadrada), nunca estica
      // na vertical de uma janela alta.
      expect((cell.height - cell.width).abs(), lessThanOrEqualTo(8.0));
      expect(tester.takeException(), isNull);
    });
  });

  group('§7 — Dia selecionado com contorno DOURADO', () {
    testWidgets('a célula selecionada usa o ouro, não o cyan', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(tester, today: _today);

      final materials = tester.widgetList<Material>(
        find.ancestor(
          of: find.byKey(const Key('agenda_day_2026-08-08')),
          matching: find.byType(Material),
        ),
      );

      bool hasSide(Color color) => materials.any((m) {
        final shape = m.shape;
        return shape is RoundedRectangleBorder && shape.side.color == color;
      });

      expect(
        hasSide(AgendaProTokens.primaryAction),
        isTrue,
        reason: 'seleção = contorno dourado (§7)',
      );
      expect(
        hasSide(AgendaProTokens.interaction),
        isFalse,
        reason: 'o contorno da seleção não é mais cyan',
      );
    });
  });

  group('§9 — Clique em dia de OUTRO mês', () {
    testWidgets('seleciona a data E navega o calendário para aquele mês', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = await pumpAgendaApp(tester, today: _today);

      // 02/09/2026 aparece como dia de alinhamento no grid de agosto.
      final otherMonthDay = find.byKey(const Key('agenda_day_2026-09-02'));
      expect(otherMonthDay, findsOneWidget);

      await tester.ensureVisible(otherMonthDay);
      await tester.pumpAndSettle();
      await tester.tap(otherMonthDay);
      await tester.pumpAndSettle();

      final state = container.read(agendaproViewStateProvider);
      expect(state.selectedDay, DateTime(2026, 9, 2));
      expect(
        state.visibleMonth,
        DateTime(2026, 9),
        reason: 'o calendário acompanha o mês do dia clicado',
      );
    });
  });

  group('§9/§10 — Mês e data longa', () {
    testWidgets('as setas de mês NÃO alteram a data selecionada', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = await pumpAgendaApp(tester, today: _today);

      await tester.tap(find.byKey(const Key('agenda_calendar_previous_month')));
      await tester.pumpAndSettle();

      final state = container.read(agendaproViewStateProvider);
      expect(state.visibleMonth, DateTime(2026, 7));
      expect(state.selectedDay, DateTime(2026, 8, 8));

      await tester.tap(find.byKey(const Key('agenda_calendar_next_month')));
      await tester.pumpAndSettle();
      expect(
        container.read(agendaproViewStateProvider).visibleMonth,
        DateTime(2026, 8),
      );
    });

    testWidgets('data longa traz o "de" antes do ano', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpAgendaApp(
        tester,
        today: _today,
        blocks: [
          _block(
            id: 'b-alfa',
            title: 'Convenção Anual da Alfa Group',
            start: DateTime(2026, 8, 8, 9),
          ),
        ],
      );

      // A folha do dia traz a data em três partes (dia / dia da semana / mês).
      final panel = find.byKey(const Key('agenda_day_details'));
      expect(
        tester
            .widget<Text>(find.byKey(const Key('agenda_notebook_day_number')))
            .data,
        '08',
      );
      expect(
        find.descendant(of: panel, matching: find.text('Sábado')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: panel, matching: find.text('Agosto de 2026')),
        findsOneWidget,
      );
      expect(find.text('1 evento'), findsOneWidget);
      expect(
        inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
        findsOneWidget,
      );
    });
  });
}
