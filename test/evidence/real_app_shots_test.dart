import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/main.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';

Widget _app() => ProviderScope(
  overrides: [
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

Future<void> _boot(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
  if (find.text('Entrar').evaluate().isNotEmpty) {
    await tester.tap(find.text('Entrar').first);
    await tester.pumpAndSettle();
  }
}

Future<void> _go(WidgetTester tester, String route) async {
  AppRouter.router.go(route);
  await tester.pump();
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 600));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_real/$name.png'),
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

  testWidgets('REAL app — agenda 1586x992', (tester) async {
    tester.view.physicalSize = const Size(1586, 992);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _boot(tester);
    await _go(tester, AppRoutes.agenda);
    await _shot(tester, 'real_agenda_1586x992');
  });

  testWidgets('REAL app — dashboard 1586x992', (tester) async {
    tester.view.physicalSize = const Size(1586, 992);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _boot(tester);
    await _go(tester, AppRoutes.dashboard);
    await _shot(tester, 'real_dashboard_1586x992');
  });

  testWidgets('REAL app — visao geral mobile 430x932', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _boot(tester);
    await _go(tester, AppRoutes.dashboard);
    await _shot(tester, 'real_visao_geral_430x932');
  });

  testWidgets('REAL app — agenda mobile 430x932', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _boot(tester);
    await _go(tester, AppRoutes.agenda);
    await _shot(tester, 'real_agenda_430x932');
  });
}
