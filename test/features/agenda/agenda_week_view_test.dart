import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';

import 'agenda_test_helpers.dart';

/// ABA SEMANA — homologação funcional da visualização semanal.
///
/// Cobre os pontos exigidos: dias corretos (Dom→Sáb), eventos reais
/// distribuídos por data/horário, virada de meia-noite recortada por dia,
/// navegação entre semanas, "Hoje", seleção → detalhe existente, ida para a
/// folha do dia e estado vazio declarado. Nenhum dado fictício: os blocos são
/// os MESMOS que a Agenda do Dia consome.
AgendaBlock _block(
  String id,
  String title,
  DateTime start,
  DateTime end,
) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );
}

final _today = DateTime(2026, 10, 21, 9); // quarta-feira

final _blocks = [
  _block(
    'qua',
    'Evento de Quarta',
    DateTime(2026, 10, 21, 18),
    DateTime(2026, 10, 21, 20),
  ),
  _block(
    'sex',
    'Evento de Sexta',
    DateTime(2026, 10, 23, 9),
    DateTime(2026, 10, 23, 11),
  ),
  _block(
    'virada',
    'Evento que vira a noite',
    DateTime(2026, 10, 23, 22),
    DateTime(2026, 10, 24, 2),
  ),
  // Cruza a virada da SEMANA: sábado 24 → domingo 25.
  _block(
    'semana',
    'Evento que cruza a semana',
    DateTime(2026, 10, 24, 23),
    DateTime(2026, 10, 25, 3),
  ),
];

Future<void> _openWeek(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('agenda_view_week')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {});

  testWidgets('abre a semana do dia em foco com os SETE dias Dom→Sáb', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);
    await _openWeek(tester);

    expect(find.byKey(const Key('agenda_week_view')), findsOneWidget);
    // 18/10 (domingo) → 24/10 (sábado).
    for (final key in const [
      '2026-10-18',
      '2026-10-19',
      '2026-10-20',
      '2026-10-21',
      '2026-10-22',
      '2026-10-23',
      '2026-10-24',
    ]) {
      expect(
        find.byKey(Key('agenda_week_day_$key')),
        findsOneWidget,
        reason: 'coluna do dia $key',
      );
    }
    expect(
      find.byKey(const Key('agenda_week_day_2026-10-25')),
      findsNothing,
      reason: 'a semana termina no sábado',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('eventos reais aparecem no dia e na ordem cronológica', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);
    await _openWeek(tester);

    final wednesday = find.byKey(const Key('agenda_week_day_2026-10-21'));
    expect(
      find.descendant(of: wednesday, matching: find.text('Evento de Quarta')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: wednesday, matching: find.text('18:00–20:00')),
      findsOneWidget,
    );

    // Sexta tem DOIS eventos (09:00 e 22:00) — a ordem é a do relógio.
    final friday = find.byKey(const Key('agenda_week_day_2026-10-23'));
    final fridayTitles = tester
        .widgetList<Text>(find.descendant(of: friday, matching: find.byType(Text)))
        .map((text) => text.data)
        .whereType<String>()
        .toList(growable: false);
    final firstIndex = fridayTitles.indexOf('Evento de Sexta');
    final secondIndex = fridayTitles.indexOf('Evento que vira a noite');
    expect(firstIndex, isNonNegative);
    expect(secondIndex, greaterThan(firstIndex));

    // Nada inventado: quinta-feira está vazia.
    final thursday = find.byKey(const Key('agenda_week_day_2026-10-22'));
    expect(
      find.descendant(of: thursday, matching: find.text('—')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('compromisso que vira a meia-noite aparece nos DOIS dias, '
      'com o horário recortado', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);
    await _openWeek(tester);

    final friday = find.byKey(const Key('agenda_week_day_2026-10-23'));
    final saturday = find.byKey(const Key('agenda_week_day_2026-10-24'));
    expect(
      find.descendant(of: friday, matching: find.text('22:00–24:00')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: saturday, matching: find.text('00:00–02:00')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: saturday,
        matching: find.text('Evento que vira a noite'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('setas navegam entre semanas e "Hoje" volta para a semana atual', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);
    await _openWeek(tester);

    expect(find.text('SEMANA DE 18 OUT — 24 OUT 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda_week_next')));
    await tester.pumpAndSettle();
    expect(find.text('SEMANA DE 25 OUT — 31 OUT 2026'), findsOneWidget);
    // O evento da virada continua no domingo 25, recortado.
    final sunday = find.byKey(const Key('agenda_week_day_2026-10-25'));
    expect(
      find.descendant(of: sunday, matching: find.text('00:00–03:00')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: sunday,
        matching: find.text('Evento que cruza a semana'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('agenda_week_next')));
    await tester.pumpAndSettle();
    expect(find.text('SEMANA DE 01 NOV — 07 NOV 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda_week_previous')));
    await tester.pumpAndSettle();
    expect(find.text('SEMANA DE 25 OUT — 31 OUT 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda_week_today')));
    await tester.pumpAndSettle();
    expect(find.text('SEMANA DE 18 OUT — 24 OUT 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('semana sem compromissos declara o vazio (não fica em branco)', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: const []);
    await _openWeek(tester);

    expect(find.byKey(const Key('agenda_week_empty')), findsOneWidget);
    expect(find.text('Nenhum compromisso nesta semana.'), findsOneWidget);
    // Mesmo vazia, a grade continua mostrando os sete dias.
    expect(find.byKey(const Key('agenda_week_day_2026-10-21')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar no evento abre o detalhe existente', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);
    await _openWeek(tester);

    await tester.tap(find.text('Evento de Quarta'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda_modal_kind_label')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar no cabeçalho do dia abre a folha do dia naquela data', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);
    await _openWeek(tester);

    final fridayHeader = find.byKey(const Key('agenda_week_day_2026-10-23'));
    await tester.tap(
      find.descendant(of: fridayHeader, matching: find.text('Sex')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('agenda_week_view')), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('agenda_notebook_day_number')))
          .data,
      '23',
    );
    expect(tester.takeException(), isNull);
  });
}
