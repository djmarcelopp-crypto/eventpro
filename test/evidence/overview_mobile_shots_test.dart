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

/// HARNESS DE EVIDÊNCIA — VISÃO GERAL MOBILE (composição aprovada)
///
/// Sobe o `EventProApp` real (banco em memória, clima desligado) e grava as
/// capturas do escopo desta entrega: a tela inicial sem bloco de acesso rápido
/// e a barra inferior personalizável.
///
/// Rodar com:
///   flutter test test/evidence/overview_mobile_shots_test.dart --update-goldens
/// As imagens saem em test/evidence/shots_overview/.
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
    // Atalhos da barra em memória: o harness não deve tocar preferência real
    // do aparelho (path_provider não existe na árvore de teste).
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
  // A Visão Geral é o destino do shell: o harness entra direto na rota (a
  // tela de acesso não é objeto deste evidência).
  AppRouter.router.go(AppRoutes.dashboard);
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_overview/$name.png'),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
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

  testWidgets('iPhone 430x932 — Visão Geral sem acesso rápido', (tester) async {
    await _boot(tester, const Size(430, 932));
    await _shot(tester, '20_iphone_visao_geral_topo');

    // Rola até o fim da tela: agenda de hoje, resumo do dia, atenção e
    // atividades — sem bloco de acesso rápido (os atalhos são a barra).
    await tester.drag(
      find.byKey(const Key('dashboard_mobile_scroll')),
      const Offset(0, -420),
    );
    await _settle(tester);
    await _shot(tester, '21_iphone_visao_geral_fim');

    // Nenhum atalho de módulo no corpo: eles são a barra inferior.
    expect(find.text('ACESSO RÁPIDO'), findsNothing);
    expect(
      find.byKey(const Key('dashboard_mobile_quick_access')),
      findsNothing,
    );
  });

  testWidgets('iPhone 430x932 — gaveta e personalização da barra', (
    tester,
  ) async {
    await _boot(tester, const Size(430, 932));

    // A gaveta abre com "Personalizar atalhos" no topo (descoberta real).
    await tester.tap(find.byKey(const Key('dashboard_mobile_menu')));
    await tester.pumpAndSettle();
    await _shot(tester, '23_iphone_gaveta_personalizar');

    await tester.tap(find.text('Personalizar atalhos'));
    await tester.pumpAndSettle();
    await _shot(tester, '24_iphone_editor_atalhos');

    // Troca Clientes por Contratos e salva.
    await tester.tap(
      find.byKey(const Key('app_shell_shortcut_remove_Clientes')),
    );
    await tester.pumpAndSettle();
    final addContracts = find.byKey(
      const Key('app_shell_shortcut_add_Contratos'),
    );
    await tester.ensureVisible(addContracts);
    await tester.pumpAndSettle();
    await tester.tap(addContracts);
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('app_shell_shortcuts_save'));
    await tester.tap(save);
    await tester.pumpAndSettle();
    await _shot(tester, '25_iphone_barra_personalizada');

    // A barra reflete a escolha e continua sem DJ PRO AI fixo.
    expect(
      find.descendant(
        of: find.byKey(const Key('app_shell_bottom_bar')),
        matching: find.text('Contratos'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('app_shell_bottom_bar')),
        matching: find.text('DJ PRO AI'),
      ),
      findsNothing,
    );
  });
}
