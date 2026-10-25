import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/operations/new_operational_lot_screen.dart';
import 'package:eventpro/features/operations/operational_lot_detail_screen.dart';
import 'package:eventpro/features/operations/operational_lots_screen.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Pumps the LOTES OPERACIONAIS module inside a real GoRouter with the same
/// route map used by the app, following the approved OPPER PRO test harness
/// (see equipment/team helpers). Providers are replaced through [overrides].
///
/// When [settle] is false, the initial pump settles a single frame instead of
/// calling `pumpAndSettle` (useful for loading-state tests with a blocked
/// repository, where the spinner animates forever and would time out).
Future<ProviderContainer> pumpOperationsApp(
  WidgetTester tester, {
  required List<Override> overrides,
  String initialLocation = AppRoutes.operationsLots,
  Size surfaceSize = const Size(1280, 900),
  bool settle = true,
}) async {
  final container = ProviderContainer(overrides: overrides);

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.dashboard,
        builder: (context, state) =>
            const Scaffold(body: Text('DASHBOARD_BODY')),
      ),
      GoRoute(
        path: AppRoutes.operationsLots,
        builder: (context, state) => const OperationalLotsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (context, state) => CustomTransitionPage(
              opaque: false,
              transitionDuration: const Duration(milliseconds: 200),
              reverseTransitionDuration: const Duration(milliseconds: 200),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) =>
                      FadeTransition(opacity: animation, child: child),
              child: NewOperationalLotScreen(
                initialQuoteId: state.uri.queryParameters['quoteId'],
              ),
            ),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                OperationalLotDetailScreen(lotId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );

  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        scaffoldMessengerKey: EventProApp.scaffoldMessengerKey,
        locale: const Locale('pt', 'BR'),
        routerConfig: router,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

  addTearDown(container.dispose);
  return container;
}
