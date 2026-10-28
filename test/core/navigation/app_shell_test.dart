import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/navigation/app_shell.dart';
import 'package:eventpro/core/navigation/app_shell_bottom_bar.dart';
import 'package:eventpro/core/navigation/app_shell_destination.dart';
import 'package:eventpro/core/navigation/app_shell_shortcuts.dart';
import 'package:eventpro/core/theme/app_colors.dart';
import 'package:eventpro/core/theme/app_icons.dart';
import 'package:eventpro/core/widgets/app_page_header.dart';
import 'package:eventpro/features/assistant/presentation/play/play_page.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  group('AppShell', () {
    Widget buildApp({
      required Size size,
      String initial = AppRoutes.dashboard,
      List<String>? shortcuts,
    }) {
      final router = GoRouter(
        initialLocation: initial,
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: AppRoutes.splash,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Raiz'),
                  body: Text('ROOT_BODY'),
                ),
              ),
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Centro de Operações'),
                  body: Text('DASHBOARD_BODY'),
                ),
              ),
              GoRoute(
                path: AppRoutes.assistant,
                builder: (context, state) => const PlayPage(),
              ),
              GoRoute(
                path: AppRoutes.clients,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Clientes'),
                  body: Text('CLIENTS_BODY'),
                ),
              ),
              GoRoute(
                path: AppRoutes.agenda,
                builder: (context, state) =>
                    const Scaffold(body: Text('AGENDA_BODY')),
              ),
              GoRoute(
                path: AppRoutes.quotes,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Orçamentos'),
                  body: Text('QUOTES_BODY'),
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => Scaffold(
                      appBar: const AppPageHeader(title: 'Orçamento'),
                      body: Text('QUOTE_DETAIL_${state.pathParameters['id']}'),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: AppRoutes.financial,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Financeiro'),
                  body: Text('FINANCIAL_BODY'),
                ),
              ),
            ],
          ),
        ],
      );

      return ProviderScope(
        overrides: [
          appShellShortcutsStoreProvider.overrideWithValue(
            _MemoryShortcutsStore(shortcuts),
          ),
        ],
        child: MediaQuery(
          data: MediaQueryData(size: size),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
    }

    testWidgets('uses NavigationRail at width >= 900', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.clients),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
      expect(find.byKey(const Key('app_shell_drawer')), findsNothing);

      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_shell_rail')),
      );
      expect(rail.indicatorColor, AppColors.primary);
      expect(rail.selectedIconTheme?.color, AppColors.background);
      // Label selecionado legível sobre o fundo dourado (não dourado-no-dourado).
      expect(rail.selectedLabelTextStyle?.color, AppColors.background);
      // Ícone do destino selecionado usa cor escura de alto contraste.
      final selectedGlyph = appShellDestinations[rail.selectedIndex ?? 0].glyph;
      final selectedIcon = tester.widgetList<AppIcon>(
        find.byWidgetPredicate(
          (widget) => widget is AppIcon && widget.glyph == selectedGlyph,
        ),
      );
      expect(selectedIcon, isNotEmpty);
      expect(selectedIcon.first.color, AppColors.background);
    });

    testWidgets('desktop menu button collapses and restores rail', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.splash),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
      await tester.tap(find.byKey(const Key('app_page_menu_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app_shell_rail')), findsNothing);

      await tester.tap(find.byKey(const Key('app_page_menu_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
    });

    testWidgets('Agenda ocupa a largura total, SEM menu lateral (full-bleed)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.agenda),
      );
      await tester.pumpAndSettle();

      // A composição MASTER da Agenda ganha a área horizontal do menu.
      expect(find.text('AGENDA_BODY'), findsOneWidget);
      expect(find.byKey(const Key('app_shell_rail')), findsNothing);
    });

    testWidgets('Visão Geral preserva o menu lateral original do OPPER PRO', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.dashboard),
      );
      await tester.pumpAndSettle();

      // O menu lateral é o original: navegação, dimensões e comportamento.
      expect(find.text('DASHBOARD_BODY'), findsOneWidget);
      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);

      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_shell_rail')),
      );
      expect(rail.selectedIndex, 0, reason: 'Visão Geral é a 1ª entrada');
      expect(rail.destinations.length, appShellDestinations.length);

      // O controle do cabeçalho continua recolhendo/restaurando o menu.
      await tester.tap(find.byKey(const Key('app_page_menu_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app_shell_rail')), findsNothing);
      await tester.tap(find.byKey(const Key('app_page_menu_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
    });

    testWidgets('as demais telas continuam com o menu lateral', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.clients),
      );
      await tester.pumpAndSettle();

      expect(find.text('CLIENTS_BODY'), findsOneWidget);
      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
    });

    testWidgets('uses Drawer scaffold at width < 900', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(buildApp(size: const Size(390, 800)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_shell_scaffold')), findsOneWidget);
      expect(find.byKey(const Key('app_shell_rail')), findsNothing);

      await tester.tap(find.byKey(const Key('app_page_menu_button')));
      await tester.pumpAndSettle();
      expect(find.text('OPPER PRO'), findsOneWidget);
    });

    test('DJ PRO AI destination exists and maps to /assistant', () {
      expect(AppRoutes.assistant, '/assistant');
      final play = appShellDestinations.firstWhere(
        (d) => d.label == 'DJ PRO AI',
      );
      expect(play.route, AppRoutes.assistant);
      expect(
        appShellSelectedIndex(AppRoutes.assistant),
        appShellDestinations.indexWhere((d) => d.label == 'DJ PRO AI'),
      );
    });

    test(
      'Faturamento is not a lateral destination and Billing route remains',
      () {
        expect(
          appShellDestinations.any((d) => d.label == 'Faturamento'),
          isFalse,
        );
        expect(AppRoutes.invoices, '/invoices');
      },
    );

    test('operations lots highlight Operações in the rail', () {
      final logisticsIndex = appShellDestinations.indexWhere(
        (d) => d.label == 'Logística',
      );
      final operationsIndex = appShellDestinations.indexWhere(
        (d) => d.label == 'Operações',
      );
      final overviewIndex = appShellDestinations.indexWhere(
        (d) => d.label == 'Visão Geral',
      );
      expect(logisticsIndex, greaterThanOrEqualTo(0));
      expect(operationsIndex, greaterThanOrEqualTo(0));
      expect(overviewIndex, greaterThanOrEqualTo(0));
      expect(logisticsIndex, isNot(equals(operationsIndex)));
      expect(operationsIndex, isNot(equals(overviewIndex)));

      // Lista e ficha da operação destacam OPERAÇÕES; veículos destacam
      // LOGÍSTICA; o painel inicial destaca VISÃO GERAL.
      expect(appShellSelectedIndex(AppRoutes.operationsLots), operationsIndex);
      expect(
        appShellSelectedIndex(AppRoutes.operationsLotDetail('lot-1')),
        operationsIndex,
      );
      expect(appShellSelectedIndex(AppRoutes.vehicles), logisticsIndex);
      expect(appShellSelectedIndex(AppRoutes.dashboard), overviewIndex);
    });

    testWidgets('rail selects DJ PRO AI when location is /assistant', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.assistant),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayPage), findsOneWidget);
      expect(find.text('DJ PRO AI'), findsWidgets);
      // Cabeçalho da referência: identificação e presença, sem subtítulo.
      expect(find.byType(DjProOnlineIndicator), findsOneWidget);

      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_shell_rail')),
      );
      expect(
        rail.selectedIndex,
        appShellDestinations.indexWhere((d) => d.label == 'DJ PRO AI'),
      );
    });
  });

  group('AppShell bottom bar (prancha master)', () {
    Widget buildApp({required String initial, List<String>? shortcuts}) {
      final router = GoRouter(
        initialLocation: initial,
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Visão Geral'),
                  body: Text('DASHBOARD_BODY'),
                ),
              ),
              GoRoute(
                path: AppRoutes.assistant,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'DJ PRO AI'),
                  body: Text('ASSISTANT_BODY'),
                ),
              ),
              GoRoute(
                path: AppRoutes.clients,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Clientes'),
                  body: Text('CLIENTS_BODY'),
                ),
              ),
              GoRoute(
                path: AppRoutes.agenda,
                builder: (context, state) =>
                    const Scaffold(body: Text('AGENDA_BODY')),
              ),
              GoRoute(
                path: AppRoutes.quotes,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Orçamentos'),
                  body: Text('QUOTES_BODY'),
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => Scaffold(
                      appBar: const AppPageHeader(title: 'Orçamento'),
                      body: Text('QUOTE_DETAIL_${state.pathParameters['id']}'),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: AppRoutes.financial,
                builder: (context, state) => const Scaffold(
                  appBar: AppPageHeader(title: 'Financeiro'),
                  body: Text('FINANCIAL_BODY'),
                ),
              ),
            ],
          ),
        ],
      );

      return ProviderScope(
        overrides: [
          appShellShortcutsStoreProvider.overrideWithValue(
            _MemoryShortcutsStore(shortcuts),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      );
    }

    Future<void> pumpCompact(
      WidgetTester tester, {
      required String initial,
    }) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      await tester.pumpWidget(buildApp(initial: initial));
      await tester.pumpAndSettle();
    }

    testWidgets('mobile: barra visível com os 5 destinos da prancha', (
      tester,
    ) async {
      await pumpCompact(tester, initial: AppRoutes.dashboard);

      expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);

      for (final label in const [
        'Visão Geral',
        'Agenda',
        'Clientes',
        'Orçamentos',
        'Financeiro',
      ]) {
        expect(
          find.descendant(
            of: find.byKey(const Key('app_shell_bottom_bar')),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: 'destino "$label" deve estar na barra inferior',
        );
      }

      // O DJ PRO AI saiu da barra fixa: continua na gaveta e na rota.
      expect(
        find.descendant(
          of: find.byKey(const Key('app_shell_bottom_bar')),
          matching: find.text('DJ PRO AI'),
        ),
        findsNothing,
        reason: 'DJ PRO AI não é mais item fixo da barra',
      );

      // Home fixa + quatro atalhos: nada a mais, nada a menos.
      expect(find.byType(GestureDetector), findsWidgets);
      expect(appShellBarRoutes(null).length, 5);
      expect(
        appShellBottomBarSelectedIndex(AppRoutes.dashboard),
        0,
        reason: 'Visão Geral é o primeiro item (tela inicial da prancha)',
      );
    });

    testWidgets('mobile: tocar em Agenda navega e move o destaque', (
      tester,
    ) async {
      await pumpCompact(tester, initial: AppRoutes.dashboard);

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('app_shell_bottom_bar')),
          matching: find.text('Agenda'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AGENDA_BODY'), findsOneWidget);
      expect(
        appShellBottomBarSelectedIndex(AppRoutes.agenda),
        appShellBarRoutes(null).indexOf(AppRoutes.agenda),
      );
    });

    testWidgets('mobile: a gaveta continua sendo o índice completo', (
      tester,
    ) async {
      await pumpCompact(tester, initial: AppRoutes.dashboard);

      await tester.tap(find.byKey(const Key('app_page_menu_button')));
      await tester.pumpAndSettle();

      // Os quinze destinos seguem acessíveis pela gaveta (com rolagem: são
      // quinze itens, e o atalho de personalização fica no topo).
      final drawer = find.byKey(const Key('app_shell_drawer'));
      expect(find.text('OPPER PRO'), findsOneWidget);
      for (final destination in appShellDestinations) {
        final item = find.descendant(
          of: drawer,
          matching: find.text(destination.label),
        );
        await tester.scrollUntilVisible(
          item,
          60,
          scrollable: find
              .descendant(of: drawer, matching: find.byType(Scrollable))
              .first,
        );
        expect(item, findsWidgets, reason: '"${destination.label}" na gaveta');
      }
    });

    testWidgets('mobile: rota fora dos atalhos não inventa destaque', (
      tester,
    ) async {
      // Clientes existe como módulo, mas o usuário o tirou dos atalhos.
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      await tester.pumpWidget(
        buildApp(
          initial: AppRoutes.clients,
          shortcuts: [
            AppRoutes.agenda,
            AppRoutes.quotes,
            AppRoutes.financial,
            AppRoutes.contracts,
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Barra permanece (saída rápida), porém sem item falso em destaque.
      expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);
      expect(
        appShellBottomBarSelectedIndex(
          AppRoutes.clients,
          shortcuts: [
            AppRoutes.agenda,
            AppRoutes.quotes,
            AppRoutes.financial,
            AppRoutes.contracts,
          ],
        ),
        -1,
      );
    });

    testWidgets('mobile: tela empilhada não ganha segunda barra', (
      tester,
    ) async {
      await pumpCompact(tester, initial: AppRoutes.quotesDetail('q1'));

      expect(find.text('QUOTE_DETAIL_q1'), findsOneWidget);
      expect(
        find.byKey(const Key('app_shell_bottom_bar')),
        findsNothing,
        reason: 'detalhe já tem rodapé próprio; barra seria duplicação',
      );
    });

    testWidgets('desktop: sem barra inferior a partir de 900px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(buildApp(initial: AppRoutes.dashboard));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
      expect(find.byKey(const Key('app_shell_bottom_bar')), findsNothing);
    });

    testWidgets('paisagem/janela baixa mantém a gaveta, sem barra', (
      tester,
    ) async {
      // A prancha master é retrato; em paisagem não inventamos padrão novo.
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(buildApp(initial: AppRoutes.dashboard));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_shell_bottom_bar')), findsNothing);
      expect(find.byKey(const Key('app_shell_scaffold')), findsOneWidget);
    });

    testWidgets('iPhone SE (375×667): barra não estoura e cabe nos 5 itens', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(buildApp(initial: AppRoutes.dashboard));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final barRect = tester.getRect(
        find.byKey(const Key('app_shell_bottom_bar')),
      );
      expect(barRect.width, 375);
      for (final label in const [
        'Visão Geral',
        'Agenda',
        'Clientes',
        'Orçamentos',
        'Financeiro',
      ]) {
        final rect = tester.getRect(
          find.descendant(
            of: find.byKey(const Key('app_shell_bottom_bar')),
            matching: find.text(label),
          ),
        );
        expect(
          rect.left,
          greaterThanOrEqualTo(0),
          reason: '"$label" não pode vazar à esquerda',
        );
        expect(
          rect.right,
          lessThanOrEqualTo(375),
          reason: '"$label" não pode vazar à direita',
        );
      }
    });

    test('rotas da barra usam destinos que já existem no shell', () {
      final routes = appShellBarRoutes(null);
      expect(routes.first, AppRoutes.dashboard, reason: 'Home é fixa');
      expect(routes.length, 5);
      for (final route in routes) {
        expect(
          appShellDestinations.any((d) => d.route == route),
          isTrue,
          reason: '$route precisa ser um destino real — nenhum módulo novo',
        );
      }
      // Sem rotas repetidas.
      expect(routes.toSet().length, 5);
    });

    test('seleção: -1 fora dos atalhos, índice correto nos atalhos', () {
      expect(appShellBottomBarSelectedIndex(AppRoutes.dashboard), 0);
      expect(appShellBottomBarSelectedIndex(AppRoutes.agenda), 1);
      expect(appShellBottomBarSelectedIndex(AppRoutes.agendaDetail('a1')), 1);
      expect(appShellBottomBarSelectedIndex(AppRoutes.clients), 2);
      expect(appShellBottomBarSelectedIndex(AppRoutes.quotes), 3);
      expect(appShellBottomBarSelectedIndex(AppRoutes.financial), 4);
      // DJ PRO AI não é mais destino fixo da barra — mas a rota continua
      // existindo. A referência oficial do módulo é TELA CHEIA (sem barra,
      // com saída no cabeçalho), então não há destaque nem barra: nada de
      // navegação falsa.
      expect(appShellBottomBarSelectedIndex(AppRoutes.assistant), -1);
      expect(appShellShowsBottomBar(AppRoutes.assistant), isFalse);
      expect(appShellBottomBarSelectedIndex(AppRoutes.contracts), -1);
      expect(appShellBottomBarSelectedIndex(AppRoutes.contracts), -1);
      expect(appShellBottomBarSelectedIndex(AppRoutes.settings), -1);
    });

    test('visibilidade: só em rotas-raiz de módulo', () {
      expect(appShellShowsBottomBar(AppRoutes.dashboard), isTrue);
      expect(appShellShowsBottomBar(AppRoutes.agenda), isTrue);
      expect(appShellShowsBottomBar(AppRoutes.clients), isTrue);
      expect(appShellShowsBottomBar(AppRoutes.operationsLots), isTrue);
      // Empilhadas e formulários não recebem barra.
      expect(appShellShowsBottomBar(AppRoutes.quotesDetail('q1')), isFalse);
      expect(appShellShowsBottomBar(AppRoutes.clientsNew), isFalse);
      expect(appShellShowsBottomBar(AppRoutes.agendaNew), isFalse);
      expect(appShellShowsBottomBar(AppRoutes.financialNew), isFalse);
    });

    group('atalhos personalizáveis da barra', () {
      test('padrão: quatro atalhos válidos, sem a Home', () {
        expect(defaultAppShellShortcutRoutes.length, appShellShortcutSlots);
        expect(
          defaultAppShellShortcutRoutes,
          isNot(contains(appShellHomeRoute)),
          reason: 'a Home é fixa, não ocupa vaga',
        );
        expect(defaultAppShellShortcutRoutes.toSet().length, 4);
        for (final route in defaultAppShellShortcutRoutes) {
          expect(isAppShellShortcutRoute(route), isTrue);
        }
        // A oferta do editor exclui a Home e só tem destinos reais.
        expect(
          appShellShortcutCandidates.any((d) => d.route == appShellHomeRoute),
          isFalse,
        );
        expect(
          appShellShortcutCandidates.length,
          appShellDestinations.length - 1,
        );
      });

      test('lista inválida cai no padrão (a barra nunca fica sem atalhos)', () {
        expect(normalizeAppShellShortcuts([]), defaultAppShellShortcutRoutes);
        expect(
          normalizeAppShellShortcuts([AppRoutes.agenda, AppRoutes.agenda]),
          defaultAppShellShortcutRoutes,
        );
        expect(
          normalizeAppShellShortcuts([
            AppRoutes.agenda,
            '/rota-que-nao-existe',
            AppRoutes.quotes,
            AppRoutes.clients,
          ]),
          defaultAppShellShortcutRoutes,
        );
        expect(isAppShellShortcutRoute(appShellHomeRoute), isFalse);
      });

      test('preferência lida de JSON torto cai no padrão', () {
        expect(
          AppShellShortcutsPreference.fromJson(const {}).routes,
          defaultAppShellShortcutRoutes,
        );
        expect(
          AppShellShortcutsPreference.fromJson(const {'routes': 'x'}).routes,
          defaultAppShellShortcutRoutes,
        );
        final custom = [
          AppRoutes.contracts,
          AppRoutes.catalog,
          AppRoutes.team,
          AppRoutes.equipment,
        ];
        expect(
          AppShellShortcutsPreference.fromJson({'routes': custom}).routes,
          custom,
        );
      });

      test('controller recusa listas fora da regra e grava a válida', () async {
        final container = ProviderContainer(
          overrides: [
            appShellShortcutsStoreProvider.overrideWithValue(
              _MemoryShortcutsStore(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(appShellShortcutsProvider.future);
        final controller = container.read(appShellShortcutsProvider.notifier);

        expect(await controller.save([AppRoutes.agenda]), isFalse);
        expect(
          await controller.save([
            AppRoutes.agenda,
            AppRoutes.agenda,
            AppRoutes.quotes,
            AppRoutes.clients,
          ]),
          isFalse,
          reason: 'sem repetição',
        );
        expect(
          await controller.save([
            appShellHomeRoute,
            AppRoutes.agenda,
            AppRoutes.quotes,
            AppRoutes.clients,
          ]),
          isFalse,
          reason: 'a Home não é atalho',
        );

        final custom = [
          AppRoutes.contracts,
          AppRoutes.catalog,
          AppRoutes.team,
          AppRoutes.equipment,
        ];
        expect(await controller.save(custom), isTrue);
        expect(container.read(appShellShortcutsProvider).value, custom);
      });

      testWidgets('a barra respeita ordem e escolha do usuário', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(430, 932));
        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
        });
        final custom = [
          AppRoutes.contracts,
          AppRoutes.catalog,
          AppRoutes.team,
          AppRoutes.equipment,
        ];

        await tester.pumpWidget(
          buildApp(initial: AppRoutes.dashboard, shortcuts: custom),
        );
        await tester.pumpAndSettle();

        final labels = [
          'Visão Geral',
          'Contratos',
          'Catálogo',
          'Equipe',
          'Estoque',
        ];
        final lefts = [
          for (final label in labels)
            tester
                .getRect(
                  find.descendant(
                    of: find.byKey(const Key('app_shell_bottom_bar')),
                    matching: find.text(label),
                  ),
                )
                .center
                .dx,
        ];
        // Ordem crescente na tela = ordem escolhida.
        for (var i = 1; i < lefts.length; i++) {
          expect(lefts[i], greaterThan(lefts[i - 1]), reason: labels[i]);
        }
        // O que saiu dos atalhos não aparece na barra.
        expect(
          find.descendant(
            of: find.byKey(const Key('app_shell_bottom_bar')),
            matching: find.text('Agenda'),
          ),
          findsNothing,
        );
        // Nenhum item fixo de DJ PRO AI.
        expect(
          find.descendant(
            of: find.byKey(const Key('app_shell_bottom_bar')),
            matching: find.text('DJ PRO AI'),
          ),
          findsNothing,
        );
      });

      testWidgets('gaveta abre o editor e a barra assume a nova escolha', (
        tester,
      ) async {
        await pumpCompact(tester, initial: AppRoutes.dashboard);

        await tester.tap(find.byKey(const Key('app_page_menu_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Personalizar atalhos'));
        await tester.pumpAndSettle();

        // O editor abre com as quatro vagas atuais.
        expect(
          find.byKey(const Key('app_shell_shortcuts_editor')),
          findsOneWidget,
        );
        for (final label in const [
          'Agenda',
          'Clientes',
          'Orçamentos',
          'Financeiro',
        ]) {
          expect(
            find.byKey(Key('app_shell_shortcut_remove_$label')),
            findsOneWidget,
            reason: 'vaga de $label',
          );
        }

        // Troca Clientes por Contratos: 3 vagas → "faltam" → 4 vagas → salvar.
        await tester.tap(
          find.byKey(const Key('app_shell_shortcut_remove_Clientes')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('app_shell_shortcuts_pending')),
          findsOneWidget,
        );
        // A lista de módulos rola junto das vagas: garante o chip visível antes
        // do toque (o sheet nunca estoura, ele rola).
        final addContracts = find.byKey(
          const Key('app_shell_shortcut_add_Contratos'),
        );
        await tester.ensureVisible(addContracts);
        await tester.pumpAndSettle();
        await tester.tap(addContracts);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('app_shell_shortcuts_pending')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('app_shell_shortcuts_save')));
        await tester.pumpAndSettle();

        // Editor fechou e a barra já mostra a troca.
        expect(
          find.byKey(const Key('app_shell_shortcuts_editor')),
          findsNothing,
        );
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
            matching: find.text('Clientes'),
          ),
          findsNothing,
        );
      });

      testWidgets('gaveta continua com os quinze destinos', (tester) async {
        await pumpCompact(tester, initial: AppRoutes.dashboard);
        await tester.tap(find.byKey(const Key('app_page_menu_button')));
        await tester.pumpAndSettle();

        // A barra é atalho; a gaveta é o índice completo — inclusive DJ PRO AI.
        final drawer = find.byKey(const Key('app_shell_drawer'));
        for (final destination in appShellDestinations) {
          final item = find.descendant(
            of: drawer,
            matching: find.text(destination.label),
          );
          await tester.scrollUntilVisible(
            item,
            60,
            scrollable: find
                .descendant(of: drawer, matching: find.byType(Scrollable))
                .first,
          );
          expect(
            item,
            findsWidgets,
            reason: '"${destination.label}" precisa continuar acessível',
          );
        }
      });
    });
  });
}

class _MemoryShortcutsStore extends AppShellShortcutsStore {
  _MemoryShortcutsStore([List<String>? initial])
    : routes = List.of(initial ?? defaultAppShellShortcutRoutes);

  List<String> routes;

  @override
  Future<AppShellShortcutsPreference> read() async =>
      AppShellShortcutsPreference(List.of(routes));

  @override
  Future<void> write(AppShellShortcutsPreference preference) async {
    routes = List.of(preference.routes);
  }
}
