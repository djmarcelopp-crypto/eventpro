import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/main.dart';

import '../test/features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../test/features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../test/features/clients/fakes/client_repository_test_overrides.dart';
import '../test/features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../test/features/financial/fakes/financial_repository_test_overrides.dart';
import '../test/features/quotes/fakes/quote_repository_test_overrides.dart';
import '../test/features/settings/fakes/company_profile_repository_test_overrides.dart';

/// SMOKE REAL NO IPHONE — app de produção, dados em memória.
///
/// Sobe o `EventProApp` (router e shell reais) no aparelho físico e percorre
/// HOME, Agenda mobile, navegação, Clientes, Catálogo, Orçamentos e
/// Financeiro. O banco é `NativeDatabase.memory()`: nenhum arquivo, nenhuma
/// regra comercial e nenhum dado real é tocado — em especial nenhum compromisso
/// é criado. Serve para provar, no hardware, que as telas montam sem exceção.
Widget _app() {
  return ProviderScope(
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
      // Sem o port de clima o cartão dispara Open-Meteo/path_provider e o
      // pumpAndSettle não assenta (mesmo isolamento dos harnesses aprovados).
      agendaWeatherPortProvider.overrideWithValue(null),
    ],
    child: const EventProApp(),
  );
}

/// `pump` com duração fixa: telas reais mantêm animações contínuas e o
/// `pumpAndSettle` nunca chegaria ao fim.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Finder _barItem(String label) => find.descendant(
  of: find.byKey(const Key('app_shell_bottom_bar')),
  matching: find.text(label),
);

Future<void> _tapBar(WidgetTester tester, String label) async {
  await tester.tap(_barItem(label));
  await _settle(tester);
}

Future<void> _openFromDrawer(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('app_page_menu_button')));
  await _settle(tester);
  await tester.tap(
    find.descendant(of: find.byType(Drawer), matching: find.text(label)).first,
  );
  await _settle(tester);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('iPhone físico: HOME, Agenda mobile, navegação e módulos', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    AppRouter.router.go(AppRoutes.splash);
    await _settle(tester);
    expect(
      find.text('Entrar'),
      findsOneWidget,
      reason: 'a abertura precisa renderizar com o app real',
    );
    await tester.tap(find.text('Entrar'));
    await _settle(tester);
    expect(find.text('Entrar'), findsNothing);

    // ── 1. HOME (Visão Geral mobile) ──────────────────────────────────────
    expect(find.byKey(const Key('dashboard_mobile_scroll')), findsOneWidget);
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);

    // ── 2. Agenda mobile (composição da referência 05) ────────────────────
    await _tapBar(tester, 'Agenda');
    expect(
      find.byKey(const Key('agenda_mobile_scroll')),
      findsOneWidget,
      reason: 'em 430px a Agenda deve montar a composição mobile',
    );
    expect(find.text('Adicionar à Agenda'), findsWidgets);

    // ── 3. Orçamentos ─────────────────────────────────────────────────────
    await _tapBar(tester, 'Orçamentos');
    expect(find.byKey(const Key('quotes_empty_state')), findsOneWidget);

    // ── 4. Financeiro ─────────────────────────────────────────────────────
    await _tapBar(tester, 'Financeiro');
    expect(find.byKey(const Key('financial_new_entry_button')), findsWidgets);

    // ── 5. DJ PRO AI ──────────────────────────────────────────────────────
    await _tapBar(tester, 'DJ PRO AI');
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);

    // ── 6. Clientes (pela gaveta) ─────────────────────────────────────────
    await _openFromDrawer(tester, 'Clientes');
    expect(find.byKey(const Key('clients_empty_state')), findsOneWidget);

    // ── 7. Catálogo (pela gaveta) ─────────────────────────────────────────
    await _openFromDrawer(tester, 'Catálogo');
    expect(find.byKey(const Key('catalog_empty_state')), findsOneWidget);

    // ── 8. volta à HOME pela barra ────────────────────────────────────────
    await _tapBar(tester, 'Visão Geral');
    expect(find.byKey(const Key('dashboard_mobile_scroll')), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
