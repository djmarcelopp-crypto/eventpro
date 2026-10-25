import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_operator_initials.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/providers/company_profile_provider.dart';

import 'agenda_test_helpers.dart';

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

final _today = DateTime(2026, 10, 21, 9);

final _blocks = [
  _block(
    'out',
    'Evento de Outubro',
    DateTime(2026, 10, 21, 18),
    DateTime(2026, 10, 21, 20),
  ),
  _block(
    'nov',
    'Evento de Novembro',
    DateTime(2026, 11, 5, 19),
    DateTime(2026, 11, 5, 22),
  ),
];

void main() {
  group('iniciais do perfil', () {
    test('usa as duas primeiras palavras nominais', () {
      expect(
        operatorInitialsFromTradeName('MARCELO PP FESTAS & EVENTOS'),
        'MP',
      );
      expect(operatorInitialsFromTradeName('OPPER PRO'), 'OP');
    });

    test('ignora conectivos e sufixos societários', () {
      expect(operatorInitialsFromTradeName('A & B EVENTOS ME'), 'AB');
    });

    test('palavra única usa as duas primeiras letras', () {
      expect(operatorInitialsFromTradeName('Marcelo'), 'MA');
      expect(operatorInitialsFromTradeName('O'), 'O');
    });

    test('sem nome não inventa iniciais', () {
      expect(operatorInitialsFromTradeName(null), isNull);
      expect(operatorInitialsFromTradeName('   '), isNull);
      expect(operatorInitialsFromTradeName('& ME LTDA'), isNull);
    });
  });

  testWidgets('avatar mostra as iniciais reais e abre o perfil da empresa', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = await pumpAgendaApp(
      tester,
      today: _today,
      blocks: _blocks,
    );

    // Perfil existente da empresa (mesmo provider do módulo Configurações).
    container.read(companyProfileProvider.notifier).hydrate(
      CompanyProfile(
        tradeName: 'MARCELO PP FESTAS & EVENTOS',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MP'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsNothing);

    await tester.tap(
      find.byKey(const Key('agenda_operator_profile_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('settings-company-placeholder'), findsOneWidget);

    // Voltar retorna para a Agenda (o push não destrói o estado da tela).
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda_view_mode_toggle')), findsOneWidget);
    expect(find.text('MP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo Mês navega entre meses sem perder a coleção real', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);

    String monthTitle() => tester
        .widget<RichText>(find.byKey(const Key('agenda_month_title')))
        .text
        .toPlainText()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    await tester.tap(find.byKey(const Key('agenda_view_month')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda_month_view')), findsOneWidget);
    expect(monthTitle(), 'Outubro 2026');

    await tester.tap(find.byKey(const Key('agenda_month_next')));
    await tester.pumpAndSettle();
    expect(monthTitle(), 'Novembro 2026');

    await tester.tap(find.byKey(const Key('agenda_month_previous')));
    await tester.pumpAndSettle();
    expect(monthTitle(), 'Outubro 2026');

    await tester.tap(find.byKey(const Key('agenda_month_today')));
    await tester.pumpAndSettle();
    expect(monthTitle(), 'Outubro 2026');
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo Lista mostra somente o mês visível e navega por mês', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);

    await tester.tap(find.byKey(const Key('agenda_view_list')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda_list_view')), findsOneWidget);
    expect(find.text('OUTUBRO 2026'), findsOneWidget);
    expect(find.text('Evento de Outubro'), findsOneWidget);
    expect(
      find.text('Evento de Novembro'),
      findsNothing,
      reason: 'a lista é do mês visível — não mistura meses',
    );

    await tester.tap(find.byKey(const Key('agenda_list_next')));
    await tester.pumpAndSettle();
    expect(find.text('NOVEMBRO 2026'), findsOneWidget);
    expect(find.text('Evento de Novembro'), findsOneWidget);
    expect(find.text('Evento de Outubro'), findsNothing);

    await tester.tap(find.byKey(const Key('agenda_list_previous')));
    await tester.pumpAndSettle();
    expect(find.text('OUTUBRO 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda_list_today')));
    await tester.pumpAndSettle();
    expect(find.text('OUTUBRO 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clima sem fonte configurada declara indisponível (sem números '
      'inventados)', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(tester, today: _today, blocks: _blocks);

    expect(
      find.byKey(const Key('agenda_weather_unavailable')),
      findsOneWidget,
    );
    expect(find.text('Clima indisponível'), findsOneWidget);
    expect(find.text('--°'), findsOneWidget);
    // Nenhuma temperatura "de exemplo" na tela.
    expect(find.textContaining('26°'), findsNothing);
    expect(find.textContaining('Máx'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modo Lista vazio declara o vazio do mês', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1584, 993));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpAgendaApp(
      tester,
      today: _today,
      blocks: [
        _block(
          'nov',
          'Evento de Novembro',
          DateTime(2026, 11, 5, 19),
          DateTime(2026, 11, 5, 22),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('agenda_view_list')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda_list_empty')), findsOneWidget);
    expect(
      find.text('Nenhum compromisso em Outubro 2026.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
