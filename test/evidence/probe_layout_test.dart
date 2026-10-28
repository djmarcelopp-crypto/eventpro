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

  testWidgets('PROBE 1586x992', (tester) async {
    tester.view.physicalSize = const Size(1586, 992);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.splash);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.agenda);
    await tester.pumpAndSettle();

    void dump(String label, Finder f) {
      if (f.evaluate().isEmpty) {
        debugPrint('PROBE $label = ABSENT');
        return;
      }
      final r = tester.getRect(f.first);
      debugPrint(
        'PROBE $label = x${r.left.toStringAsFixed(1)} '
        'y${r.top.toStringAsFixed(1)} '
        'w${r.width.toStringAsFixed(1)} h${r.height.toStringAsFixed(1)}',
      );
    }

    dump('sheet', find.byKey(const Key('agenda_day_details')));
    dump('dayNumber', find.byKey(const Key('agenda_notebook_day_number')));
    dump('overline', find.text('AGENDA DO DIA'));
    dump('calendarPanel', find.byKey(const Key('agenda_smart_module')));
    dump('weather', find.byKey(const Key('agenda_weather_card')));
    dump('upcoming', find.byKey(const Key('agenda_upcoming_events')));
    dump('dayTimeFirst', find.text('08:00'));
    dump('dayTimeLast', find.text('21:00'));
    dump('todayChip', find.text('Hoje'));
  });
}
