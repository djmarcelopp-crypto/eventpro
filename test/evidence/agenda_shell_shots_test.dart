import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell_bottom_bar.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/main.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';

/// HARNESS DE EVIDÊNCIA — AGENDA + NAVEGAÇÃO MOBILE
///
/// Sobe o `EventProApp` real (banco em memória, clima desligado) e grava as
/// capturas usadas em `docs/evidence/f4/agenda-conformidade/`.
///
/// Como reproduzir:
///   cp docs/evidence/f4/agenda-conformidade/harness/agenda_shell_shots_test.dart \
///      test/evidence/agenda_shell_shots_test.dart
///   flutter test test/evidence/agenda_shell_shots_test.dart --update-goldens
///   as imagens saem em test/evidence/shots/
Widget _app() => ProviderScope(
  overrides: [
    // Banco em MEMÓRIA: nenhum arquivo real é aberto (path_provider não
    // existe no ambiente de teste e o app não pode tocar dado de produção).
    appDatabaseProvider.overrideWith((ref) {
      final database = AppDatabase.open(executor: NativeDatabase.memory());
      ref.onDispose(database.close);
      return database;
    }),
    ...clientRepositoryOverrides(),
    ...companyProfileRepositoryOverrides(),
    ...catalogRepositoryOverrides(),
    ...contractBootstrapOverrides(),
    ...quoteRepositoryOverrides(),
    ...agendaBlockRepositoryOverrides(),
    ...financialRepositoryOverrides(),
    agendaWeatherPortProvider.overrideWithValue(null),
  ],
  child: const EventProApp(),
);

Future<void> _boot(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
}

Future<void> _tapBar(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('app_shell_bottom_bar')),
      matching: find.text(label),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await inter.load();
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await roboto.load();
  });

  testWidgets('iPhone 430x932 — os 5 destinos e a gaveta', (tester) async {
    await _boot(tester, const Size(430, 932));
    await _shot(tester, '10_iphone_visao_geral');

    await _tapBar(tester, 'Agenda');
    await _shot(tester, '11_iphone_agenda');

    // Rola a Agenda até o calendário/clima/próximos eventos.
    final scrollable = find.byType(Scrollable).first;
    await tester.drag(scrollable, const Offset(0, -520));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '12_iphone_agenda_contexto');

    await _tapBar(tester, 'Orçamentos');
    await _shot(tester, '13_iphone_orcamentos');

    await _tapBar(tester, 'Financeiro');
    await _shot(tester, '14_iphone_financeiro');

    await _tapBar(tester, 'DJ PRO AI');
    await _shot(tester, '15_iphone_djproai');

    // A gaveta é do shell da Visão Geral (o DJ PRO AI ocupa a tela inteira).
    await _tapBar(tester, 'Visão Geral');
    await tester.tap(find.byKey(const Key('app_page_menu_button')));
    await tester.pumpAndSettle();
    await _shot(tester, '16_iphone_gaveta');
  });

  testWidgets('iPhone 430x932 — formulário empilhado sem barra', (
    tester,
  ) async {
    await _boot(tester, const Size(430, 932));
    await _tapBar(tester, 'Agenda');
    final newCommitment = find.textContaining('Novo compromisso').first;
    await tester.ensureVisible(newCommitment);
    await tester.pumpAndSettle();
    await tester.tap(newCommitment);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await _shot(tester, '17_iphone_formulario_sem_barra');
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsNothing);
  });

  testWidgets('iPad 834x1112 — Agenda com barra', (tester) async {
    await _boot(tester, const Size(834, 1112));
    await _tapBar(tester, 'Agenda');
    await _shot(tester, '20_ipad_agenda');
    expect(appShellBottomBarSelectedIndex(AppRoutes.agenda), 1);
  });

  testWidgets('iPhone paisagem 932x430 — sem barra, rail', (tester) async {
    await _boot(tester, const Size(932, 430));
    await _shot(tester, '30_paisagem_visao_geral');
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsNothing);
  });

  testWidgets('desktop 1600x1000 — Agenda com rail', (tester) async {
    await _boot(tester, const Size(1600, 1000));
    // No desktop não há barra: navega pela rota, como o rail faz.
    AppRouter.router.go(AppRoutes.agenda);
    await tester.pumpAndSettle();
    await _shot(tester, '40_desktop_agenda');
  });

  testWidgets('master 1586x992 — Agenda 1:1 com a referência', (tester) async {
    await _boot(tester, const Size(1586, 992));
    AppRouter.router.go(AppRoutes.agenda);
    await tester.pumpAndSettle();
    await _shot(tester, '50_master_1586x992_agenda');
  });
}
