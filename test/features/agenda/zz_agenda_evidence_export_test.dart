import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/providers/company_profile_provider.dart';

import 'agenda_test_helpers.dart';

/// EXPORT DE EVIDÊNCIA VISUAL — não é um gate de regressão: gera os PNGs dos
/// quatro modos da Agenda em duas resoluções, com os MESMOS dados de bloco que
/// a tela consome. Rodar com:
///
///   flutter test test/features/agenda/zz_agenda_evidence_export_test.dart \
///     --update-goldens
///
/// Os arquivos nascem em `test/features/agenda/zz_evidence/`.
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

/// Espelho dos compromissos reais do banco oficial em outubro/2026 (somente
/// leitura no banco original; aqui é fixture do harness).
final _blocks = [
  _block(
    'real-21',
    'ESCOLA DA INTELIGENCIA - PREVE OBJETIVO',
    DateTime(2026, 10, 21, 18),
    DateTime(2026, 10, 21, 20),
  ),
  _block(
    'real-29',
    'INAUGURACAO IGREJA MATRIZ',
    DateTime(2026, 10, 29, 17),
    DateTime(2026, 10, 29, 21),
  ),
  _block(
    'real-30',
    'LEILAO DO AMOR - ZEBU LEILÕES',
    DateTime(2026, 10, 30, 18),
    DateTime(2026, 10, 30, 23),
  ),
];

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final container = await pumpAgendaApp(
    tester,
    today: _today,
    blocks: _blocks,
  );
  container.read(companyProfileProvider.notifier).hydrate(
    CompanyProfile(
      tradeName: 'MARCELO PP FESTAS & EVENTOS',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('zz_evidence/$name'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await loader.load();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await roboto.load();
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();
  });

  testWidgets('exporta os quatro modos em 1584x993', (tester) async {
    await _pump(tester, const Size(1584, 993));
    await _shot(tester, '01_dia_1584.png');

    await tester.tap(find.byKey(const Key('agenda_view_week')));
    await tester.pumpAndSettle();
    await _shot(tester, '02_semana_1584.png');

    await tester.tap(find.byKey(const Key('agenda_view_month')));
    await tester.pumpAndSettle();
    await _shot(tester, '03_mes_1584.png');

    await tester.tap(find.byKey(const Key('agenda_view_list')));
    await tester.pumpAndSettle();
    await _shot(tester, '04_lista_1584.png');

    // Semana SEM compromissos: navega para 01–07/11 (o banco real não tem
    // nada nessa semana) e declara o vazio.
    await tester.tap(find.byKey(const Key('agenda_view_week')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda_week_next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda_week_next')));
    await tester.pumpAndSettle();
    await _shot(tester, '05_semana_vazia_1584.png');
  });

  testWidgets('exporta os quatro modos em 1280x800', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await _shot(tester, '06_dia_1280.png');

    await tester.tap(find.byKey(const Key('agenda_view_week')));
    await tester.pumpAndSettle();
    await _shot(tester, '07_semana_1280.png');

    await tester.tap(find.byKey(const Key('agenda_view_month')));
    await tester.pumpAndSettle();
    await _shot(tester, '08_mes_1280.png');

    await tester.tap(find.byKey(const Key('agenda_view_list')));
    await tester.pumpAndSettle();
    await _shot(tester, '09_lista_1280.png');
  });
}
