import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell_shortcuts.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/main.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';

/// HARNESS DE CAPTURA — IDENTIDADE VISUAL MOBILE (27/10)
///
/// Sobe o `EventProApp` real (banco em memória, clima desligado) e grava as
/// quatro telas da conferência: abertura, login, Visão Geral e DJ PRO AI.
///
/// Rodar com:
///   flutter test test/evidence/identidade_visual_shots_test.dart --update-goldens
/// As imagens saem em test/evidence/shots_identidade/.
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
    appShellShortcutsStoreProvider.overrideWithValue(_MemoryShortcutsStore()),
  ],
  child: const EventProApp(),
);

class _MemoryShortcutsStore extends AppShellShortcutsStore {
  List<String> _routes = List.of(defaultAppShellShortcutRoutes);

  @override
  Future<AppShellShortcutsPreference> read() async =>
      AppShellShortcutsPreference(List.of(_routes));

  @override
  Future<void> write(AppShellShortcutsPreference preference) async {
    _routes = List.of(preference.routes);
  }
}

Future<void> _boot(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_identidade/$name.png'),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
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

  testWidgets('iPhone 430x932 — abertura, login, painel e DJ PRO AI', (
    tester,
  ) async {
    await _boot(tester, const Size(430, 932));
    await _settle(tester);
    await _shot(tester, '01_abertura_430x932');

    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    await _settle(tester);
    await _shot(tester, '02_login_430x932');

    await tester.tap(find.byKey(const Key('login_entrar')));
    await tester.pumpAndSettle();
    await _settle(tester);
    await _shot(tester, '03_painel_topo_430x932');

    await tester.drag(
      find.byKey(const Key('dashboard_mobile_scroll')),
      const Offset(0, -420),
    );
    await _settle(tester);
    await _shot(tester, '04_painel_fim_430x932');

    AppRouter.router.go(AppRoutes.assistant);
    await tester.pumpAndSettle();
    await _settle(tester);
    await _shot(tester, '05_dj_pro_ai_430x932');
  });
}
