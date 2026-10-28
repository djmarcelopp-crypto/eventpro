import 'dart:io';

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

/// CHECKPOINT VISUAL — candidato atual (`cursor/mobile-shell-master`).
///
/// Grava PNGs pelo gravador de golden do Flutter apontando para um diretório
/// NOVO (`test/evidence/checkpoint/shots/`): nenhum golden existente do
/// repositório é lido ou atualizado.
///
/// Um único `testWidgets` sequencial: abrir vários no mesmo arquivo fazia o
/// harness travar na segunda inicialização (router singleton + telas com
/// animação contínua). O percurso aqui é o do usuário, do primeiro frame ao
/// último checkpoint.
///
/// Reproduzir (worktree `/tmp/opp-mshell`):
///   flutter test test/evidence/checkpoint_visual_test.dart
///   PNGs em `test/evidence/checkpoint/`.
const String _outDir = 'test/evidence/checkpoint';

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

Future<void> _settle(WidgetTester tester, [int ms = 900]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  await _settle(tester);
  await _settle(tester);
}

Future<void> _tapBar(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('app_shell_bottom_bar')),
      matching: find.text(label),
    ),
  );
  await _settle(tester);
  await _settle(tester);
}

/// Grava o frame em `test/evidence/checkpoint/shots/<name>.png`.
///
/// Usa o gravador de golden do Flutter apontando para um diretório NOVO: ele
/// escreve o arquivo e **não** lê nem atualiza nenhum golden do repositório
/// (`test/features/agenda/goldens`, `p022_goldens` etc. ficam intactos).
/// O `toImage` direto foi abandonado porque travava o raster thread entre uma
/// captura e a seguinte.
Future<void> _capture(WidgetTester tester, String name) async {
  final issue = tester.takeException();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('checkpoint/shots/$name.png'),
  );
  final file = File('$_outDir/$name.png');
  final shot = File('test/evidence/checkpoint/shots/$name.png');
  if (shot.existsSync() && shot.path != file.path) {
    file.parent.createSync(recursive: true);
    shot.copySync(file.path);
  }
  // ignore: avoid_print
  print('CHECKPOINT $name ${issue == null ? "OK" : "ISSUE::$issue"}');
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

  testWidgets('checkpoint visual sequencial', (tester) async {
    addTearDown(tester.view.reset);

    // ── iPhone retrato 430×932 ────────────────────────────────────────────
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(_app());
    await _settle(tester);
    AppRouter.router.go(AppRoutes.splash);
    await _settle(tester);
    await tester.tap(find.text('Entrar'));
    await _settle(tester);
    await _settle(tester);

    await _capture(tester, '01_iphone_dashboard_430x932');

    await _tapBar(tester, 'Agenda');
    await _capture(tester, '02_iphone_agenda_430x932');

    await _tapBar(tester, 'Orçamentos');
    await _capture(tester, '05_iphone_orcamentos_430x932');

    await _tapBar(tester, 'DJ PRO AI');
    await _capture(tester, '04_iphone_djproai_430x932');

    // ── iPhone paisagem 932×430 ───────────────────────────────────────────
    await _setSize(tester, const Size(932, 430));
    AppRouter.router.go(AppRoutes.agenda);
    await _settle(tester);
    await _settle(tester);
    await _capture(tester, '03_iphone_agenda_932x430');

    // ── iPad retrato 834×1112 ─────────────────────────────────────────────
    await _setSize(tester, const Size(834, 1112));
    AppRouter.router.go(AppRoutes.dashboard);
    await _settle(tester);
    await _capture(tester, '06_ipad_dashboard_834x1112');

    await _tapBar(tester, 'Agenda');
    await _capture(tester, '07_ipad_agenda_834x1112');

    // ── desktop 1600×1000 ─────────────────────────────────────────────────
    await _setSize(tester, const Size(1600, 1000));
    AppRouter.router.go(AppRoutes.dashboard);
    await _settle(tester);
    await _capture(tester, '08_desktop_dashboard_1600x1000');
  });
}
