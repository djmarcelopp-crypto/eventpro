import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell.dart';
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
  });

  testWidgets('PROBE shell mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.splash);
    await tester.pumpAndSettle();
    if (find.text('Entrar').evaluate().isNotEmpty) {
      await tester.tap(find.text('Entrar').first);
      await tester.pumpAndSettle();
    }
    AppRouter.router.go(AppRoutes.dashboard);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    debugPrint('PROBE_SHELL ${find.byType(AppShell).evaluate().length}');
    debugPrint('PROBE_BAR ${find.byType(AppShellBottomBar).evaluate().length}');
    debugPrint('PROBE_PATH ${AppRouter.router.state.uri.path}');
    final scaffolds = find.byType(Scaffold).evaluate().length;
    debugPrint('PROBE_SCAFFOLDS $scaffolds');
    for (final e in find.byType(AppShellBottomBar).evaluate()) {
      final box = e.renderObject as RenderBox?;
      debugPrint('PROBE_BAR_RECT ${box?.localToGlobal(Offset.zero)} ${box?.size}');
    }
    tester.takeException();
  });
}
