import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/navigation/app_shell.dart';
import 'package:eventpro/core/navigation/app_shell_destination.dart';
import 'package:eventpro/core/theme/app_colors.dart';
import 'package:eventpro/core/theme/app_icons.dart';
import 'package:eventpro/core/widgets/app_page_header.dart';
import 'package:eventpro/features/assistant/presentation/play/play_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  group('AppShell', () {
    Widget buildApp({
      required Size size,
      String initial = AppRoutes.dashboard,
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
            ],
          ),
        ],
      );

      return MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp.router(routerConfig: router),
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

    testWidgets(
      'Visão Geral preserva o menu lateral original do OPPER PRO',
      (tester) async {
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
      },
    );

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
      expect(find.text('Inteligência integrada à OPPER PRO'), findsWidgets);

      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_shell_rail')),
      );
      expect(
        rail.selectedIndex,
        appShellDestinations.indexWhere((d) => d.label == 'DJ PRO AI'),
      );
    });
  });
}
