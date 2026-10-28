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

  testWidgets('PROBE dashboard 1585x992', (tester) async {
    tester.view.physicalSize = const Size(1585, 992);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.splash);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.dashboard);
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

    dump('greeting', find.textContaining('Bem-vindo de volta'));
    dump('revenueKpi', find.text('Faturamento do mês'));
    dump('openQuotes', find.text('Orçamentos abertos'));
    dump('weekEvents', find.text('Eventos na semana'));
    dump('conversion', find.text('Taxa de conversão'));
    dump('revenuePanel', find.text('Faturamento Mensal'));
    dump('statusPanel', find.text('Status dos eventos'));
    dump('upcoming', find.text('Próximos eventos'));
    dump('visaoGeralTitle', find.text('Visão Geral'));
    dump('pct0', find.text('0%'));
    dump('pct100', find.text('100%'));
    for (final element in find.text('0%').evaluate()) {
      final box = element.renderObject as RenderBox;
      final origin = box.localToGlobal(Offset.zero);
      debugPrint(
        'PROBE pctRect x${origin.dx.toStringAsFixed(1)} '
        'y${origin.dy.toStringAsFixed(1)} '
        'w${box.size.width.toStringAsFixed(1)} '
        'h${box.size.height.toStringAsFixed(1)}',
      );
    }
    for (final element in find.byType(Text).evaluate()) {
      final text = ((element.widget) as Text).data ?? '';
      if (text.contains('%')) {
        debugPrint('PROBE pctWidget "$text"');
      }
    }
    dump('scroll', find.byKey(const Key('dashboard_operations_scroll')));

    final scrollable = find.byType(Scrollable);
    debugPrint('PROBE scrollables=${scrollable.evaluate().length}');
    for (final element in scrollable.evaluate()) {
      final state = (element as StatefulElement).state as ScrollableState;
      debugPrint(
        'PROBE scrollable offset=${state.position.pixels} '
        'axis=${state.position.axis}',
      );
    }
  });
}
