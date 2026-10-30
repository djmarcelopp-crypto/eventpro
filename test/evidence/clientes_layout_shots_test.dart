// HARNESS DE EVIDÊNCIA — TELA DE CLIENTES com LISTA PREENCHIDA em iPhone.
//
// A captura do aparelho mostrou o conteúdo interno quebrando em 430×932
// (títulos dos painéis letra por letra, chips cortados). Este harness sobe o
// `EventProApp` REAL com clientes reais no repositório e mede, além de
// capturar:
//
//   • geometria de cada bloco (busca, filtros, seção, painéis, lista);
//   • qualquer texto cortado / com reticências / fora da tela;
//   • a distância do último bloco até a barra inferior.
//
// Rodar (e regravar a prévia):
//   flutter test test/evidence/clientes_layout_shots_test.dart --update-goldens
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell_shortcuts.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/main.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/clients/fakes/fake_client_repository.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();
  // Os estilos de AppTextStyles não fixam `fontFamily`: sem família, o
  // ambiente de teste cai na fonte Ahem (cada glifo com a largura do corpo) e
  // TODA medição de texto mente — o mesmo texto "não cabe" no teste e cabe no
  // aparelho. Registrar Inter como família padrão do teste elimina o artefato.
  final fallback = FontLoader('Roboto')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await fallback.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (file.existsSync()) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await icons.load();
    }
  }
}

Client _client({
  required String id,
  required String name,
  ClientType type = ClientType.individual,
  int daysAgo = 0,
  DateTime? birthday,
}) {
  return Client(
    id: id,
    createdAt: DateTime.now().subtract(Duration(days: daysAgo)),
    type: type,
    name: name,
    birthday: birthday,
    phone: '11999990000',
  );
}

/// Carteira realista: PF e PJ, recentes e antigos, aniversariantes do mês.
List<Client> _clients() {
  final now = DateTime.now();
  final month = DateTime(now.year, now.month, 15);
  return [
    _client(id: '1', name: 'Ana Souza', daysAgo: 0),
    _client(
      id: '2',
      name: 'Bruno Carvalho',
      type: ClientType.company,
      daysAgo: 1,
      birthday: month,
    ),
    _client(id: '3', name: 'Carla Menezes', daysAgo: 2),
    _client(
      id: '4',
      name: 'Diego Almeida',
      type: ClientType.company,
      daysAgo: 3,
      birthday: month,
    ),
    _client(id: '5', name: 'Eduarda Prado', type: ClientType.company, daysAgo: 40),
    _client(id: '6', name: 'Fernando Lima', daysAgo: 60),
    _client(id: '7', name: 'Giovana Reis', daysAgo: 90),
    _client(id: '8', name: 'Helena Duarte', type: ClientType.company, daysAgo: 120),
  ];
}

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

Widget _app() {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) {
        final database = AppDatabase.open(executor: NativeDatabase.memory());
        ref.onDispose(database.close);
        return database;
      }),
      ...clientRepositoryOverrides(
        repository: FakeClientRepository(initialClients: _clients()),
      ),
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
}

/// Relata texto cortado, com reticências ou fora da tela.
int _reportTexts(WidgetTester tester, String label, double width) {
  var cut = 0;
  for (final element in find.byType(RichText).evaluate()) {
    final render = element.renderObject;
    if (render is! RenderParagraph) continue;
    final text = render.text.toPlainText();
    if (text.isEmpty || text.runes.length <= 1) continue;
    final rect = tester.getRect(find.byWidget(element.widget));
    if (rect.width <= 1) continue;
    final clipped = render.didExceedMaxLines;
    final overflowX = rect.right > width + 0.5 || rect.left < -0.5;
    if (clipped || overflowX) {
      cut++;
      debugPrint('CORTE[$label] "$text" '
          'x=${rect.left.toStringAsFixed(0)}..${rect.right.toStringAsFixed(0)} '
          'reticencias=$clipped fora=$overflowX');
    }
  }
  debugPrint('CORTES[$label] = $cut');
  return cut;
}

void _reportGeometry(WidgetTester tester, String label) {
  void rect(String name, Finder finder) {
    if (finder.evaluate().isEmpty) {
      debugPrint('GEO[$label] $name = ausente');
      return;
    }
    final r = tester.getRect(finder.first);
    debugPrint('GEO[$label] $name x=${r.left.toStringAsFixed(0)}..'
        '${r.right.toStringAsFixed(0)} y=${r.top.toStringAsFixed(0)}..'
        '${r.bottom.toStringAsFixed(0)} '
        '(${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)})');
  }

  rect('busca', find.byKey(const Key('client_search_field')));
  rect('chipTodos', find.byKey(const Key('client_filter_all')));
  rect('chipPF', find.byKey(const Key('client_filter_individual')));
  rect('chipPJ', find.byKey(const Key('client_filter_company')));
  rect('ordem', find.byKey(const Key('client_sort_selector')));
  rect('ultimos', find.text('ÚLTIMOS CADASTROS'));
  rect('aniversariantes', find.text('ANIVERSARIANTES DO MÊS'));
  rect('todos', find.text('TODOS OS CLIENTES'));
  rect('barra', find.byKey(const Key('app_shell_bottom_bar')));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('Clientes com lista — 430x932 (iPhone)', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.splash);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login_entrar')));
    await tester.pumpAndSettle();
    AppRouter.router.go(AppRoutes.clients);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('clients_scroll')), findsOneWidget);
    expect(find.text('Ana Souza'), findsWidgets);

    // Diagnóstico: imprime antes de qualquer asserção, senão o teste para no
    // primeiro texto cortado e esconde o resto da geometria.
    _reportTexts(tester, 'clientes_lista_430', 430);
    _reportGeometry(tester, 'clientes_lista_430');

    // Estilo resolvido e largura intrínseca do hint da busca.
    for (final element in find.byType(RichText).evaluate()) {
      final render = element.renderObject;
      if (render is! RenderParagraph) continue;
      final text = render.text.toPlainText();
      if (!text.startsWith('Buscar')) continue;
      final intrinsic = TextPainter(
        text: render.text,
        textDirection: render.textDirection,
        maxLines: 1,
      )..layout();
      debugPrint('HINT "$text" fontSize=${render.text.style?.fontSize} '
          'letterSpacing=${render.text.style?.letterSpacing} '
          'caixa=${tester.getRect(find.byWidget(element.widget)).width} '
          'intrinseca=${intrinsic.width}');
      intrinsic.dispose();
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_clientes_layout/01_clientes_lista_430x932.png'),
    );

    // Rolado: confere a lista completa e o respiro do fim.
    await tester.drag(
      find.byKey(const Key('clients_scroll')),
      const Offset(0, -520),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(_reportTexts(tester, 'clientes_lista_rolada_430', 430), 0);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'shots_clientes_layout/02_clientes_lista_rolada_430x932.png',
      ),
    );

    // Fim da lista: o último bloco não pode encostar na barra inferior.
    await tester.drag(
      find.byKey(const Key('clients_scroll')),
      const Offset(0, -3000),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final pagination = find.textContaining('Mostrando');
    expect(pagination, findsWidgets);
    final lastRect = tester.getRect(pagination.first);
    final bar = tester.getRect(find.byKey(const Key('app_shell_bottom_bar')));
    debugPrint(
      'FIM lista: último texto termina em ${lastRect.bottom.toStringAsFixed(0)}, '
      'barra começa em ${bar.top.toStringAsFixed(0)} → '
      'respiro ${(bar.top - lastRect.bottom).toStringAsFixed(0)}',
    );
    expect(
      bar.top - lastRect.bottom,
      greaterThanOrEqualTo(16),
      reason: 'conteúdo não pode encostar na barra inferior',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_clientes_layout/03_clientes_fim_430x932.png'),
    );
  });
}
