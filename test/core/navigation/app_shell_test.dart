import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/navigation/app_shell.dart';
import 'package:eventpro/core/navigation/app_shell_destination.dart';
import 'package:eventpro/features/assistant/presentation/play/play_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  group('AppShell', () {
    Widget buildApp({required Size size, String initial = AppRoutes.dashboard}) {
      final router = GoRouter(
        initialLocation: initial,
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const Scaffold(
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
                  body: Text('CLIENTS_BODY'),
                ),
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

      await tester.pumpWidget(buildApp(size: const Size(1100, 800)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
      expect(find.byKey(const Key('app_shell_drawer')), findsNothing);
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
    });

    test('PLAY destination exists and maps to /assistant', () {
      expect(AppRoutes.assistant, '/assistant');
      final play = appShellDestinations.firstWhere((d) => d.label == 'PLAY');
      expect(play.route, AppRoutes.assistant);
      expect(
        appShellSelectedIndex(AppRoutes.assistant),
        appShellDestinations.indexWhere((d) => d.label == 'PLAY'),
      );
    });

    testWidgets('rail selects PLAY when location is /assistant', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildApp(size: const Size(1100, 800), initial: AppRoutes.assistant),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayPage), findsOneWidget);
      expect(find.text('PLAY'), findsWidgets);
      expect(
        find.text('Assistente inteligente do EventPRO'),
        findsOneWidget,
      );

      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_shell_rail')),
      );
      expect(
        rail.selectedIndex,
        appShellDestinations.indexWhere((d) => d.label == 'PLAY'),
      );
    });
  });
}
