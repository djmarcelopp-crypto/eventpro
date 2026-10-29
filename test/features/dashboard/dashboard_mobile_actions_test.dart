import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/navigation/app_shell.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/agenda/services/weather/agenda_weather_preferences_store.dart';
import 'package:eventpro/features/dashboard/dashboard_screen.dart';
import 'package:eventpro/features/dashboard/models/dashboard_alert.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';

/// ETAPA 2 — FUNCIONALIDADE da Home Mobile.
///
/// Monta a Home REAL (`DashboardScreen` → `DashboardMobileOverview`) dentro do
/// `AppShell` real, com um `GoRouter` de teste que expõe as rotas de destino
/// como stubs. Cada teste toca um controle da tela e prova que ele leva ao
/// destino certo — nada pode ser "apenas bonito".
void main() {
  const Size phone = Size(430, 932);

  final now = DateTime.now();
  final todayEvent = AgendaOccupancy(
    id: 'evt-1',
    kind: AgendaOccupancyKind.confirmed,
    title: 'Casamento Helena & Rafael',
    start: DateTime(now.year, now.month, now.day, 14),
    end: DateTime(now.year, now.month, now.day, 18),
    venue: 'Espaço Villa Bosque',
    localAddress: 'R. das Acácias, 220',
  );

  DashboardOperationsSnapshot snapshotWith({List<DashboardAlert> alerts = const []}) {
    return DashboardOperationsSnapshot(
      eventsToday: [todayEvent],
      eventsThisWeek: [todayEvent],
      agendaNextDays: [todayEvent],
      pendingQuotes: const [],
      contractsAwaitingSignature: const [],
      issuedInvoices: const [],
      plannedRevenueCents: 3884000,
      receivedRevenueCents: 1200000,
      unavailableEquipmentCount: 0,
      unavailableTeamCount: 0,
      unavailableVehicleCount: 0,
      upcomingEvents: const [],
      latestContracts: const [],
      latestInvoices: const [],
      alerts: alerts,
      recentActivities: const [],
    );
  }

  Widget harness({List<DashboardAlert> alerts = const []}) {
    final snapshot = snapshotWith(alerts: alerts);
    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: AppRoutes.dashboard,
              builder: (context, state) => const DashboardScreen(),
            ),
            for (final path in [
              AppRoutes.agenda,
              AppRoutes.quotes,
              AppRoutes.financial,
              AppRoutes.whatsapp,
              AppRoutes.clients,
            ])
              GoRoute(
                path: path,
                builder: (context, state) =>
                    Scaffold(body: Center(child: Text('STUB$path'))),
              ),
          ],
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        dashboardOperationsProvider.overrideWith(
          (ref) => AsyncValue.data(snapshot),
        ),
        agendaWeatherProvider.overrideWith(
          (ref) async => AgendaWeatherResult(
            snapshot: AgendaWeatherSnapshot(
              condition: AgendaWeatherCondition.partlyCloudy,
              temperatureC: 28,
              maxC: 31,
              minC: 19,
              locationLabel: 'São Paulo - SP',
              rainChancePercent: 10,
              windSpeedKmh: 12,
              windDirection: 'E',
              uvIndex: 6,
              hours: [
                AgendaWeatherHour(hour: now.hour, temperatureC: 28),
              ],
              observedAt: now,
            ),
            failure: AgendaWeatherFailure.none,
          ),
        ),
        agendaWeatherPreferenceProvider.overrideWith(
          (ref) async => const AgendaWeatherPreference(
            mode: AgendaWeatherLocationMode.company,
          ),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: ThemeData.dark(useMaterial3: true),
      ),
    );
  }

  Future<void> pumpPhone(WidgetTester tester) async {
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
  }

  testWidgets('menu abre a gaveta do shell', (tester) async {
    await pumpPhone(tester);
    expect(find.byType(Drawer), findsNothing);

    await tester.tap(find.byKey(const Key('dashboard_mobile_menu')));
    await tester.pumpAndSettle();

    expect(find.byType(Drawer), findsOneWidget);
  });

  testWidgets('sino abre a caixa de mensagens', (tester) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const Key('dashboard_mobile_notifications')));
    await tester.pumpAndSettle();

    expect(find.text('STUB${AppRoutes.whatsapp}'), findsOneWidget);
  });

  testWidgets('clima abre o seletor de local', (tester) async {
    await pumpPhone(tester);
    await tester.tap(find.byKey(const Key('dashboard_mobile_weather')));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('"Ver agenda" leva à Agenda', (tester) async {
    await pumpPhone(tester);
    await tester.tap(find.text('Ver agenda'));
    await tester.pumpAndSettle();

    expect(find.text('STUB${AppRoutes.agenda}'), findsOneWidget);
  });

  testWidgets('compromisso de hoje leva à Agenda', (tester) async {
    await pumpPhone(tester);
    final card = find.byKey(const Key('dashboard_mobile_today_event_evt-1'));
    expect(card, findsOneWidget);

    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(find.text('STUB${AppRoutes.agenda}'), findsOneWidget);
  });

  /// Rola a prancha até o alvo — com a grade de Módulos o corpo passa de um
  /// ecrã, então o que fica abaixo só é construído depois da rolagem.
  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    if (tester.any(target)) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      return;
    }
    await tester.scrollUntilVisible(
      target,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('indicadores do resumo levam aos módulos reais', (tester) async {
    await pumpPhone(tester);

    await scrollTo(tester, find.byKey(const Key('dashboard_mobile_kpi_quotes')));
    await tester.tap(find.byKey(const Key('dashboard_mobile_kpi_quotes')));
    await tester.pumpAndSettle();
    expect(find.text('STUB${AppRoutes.quotes}'), findsOneWidget);
  });

  testWidgets('"Ver detalhes" expande os dez indicadores', (tester) async {
    await pumpPhone(tester);
    expect(find.text('Contratos aguardando'), findsNothing);

    await scrollTo(tester, find.text('Ver detalhes'));
    await tester.tap(find.text('Ver detalhes'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Contratos aguardando'));
    expect(find.text('Contratos aguardando'), findsOneWidget);

    await scrollTo(tester, find.text('Ocultar'));
    await tester.tap(find.text('Ocultar'));
    await tester.pumpAndSettle();
    expect(find.text('Contratos aguardando'), findsNothing);
  });

  testWidgets('cartão de atenção leva ao destino do alerta', (tester) async {
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      harness(
        alerts: const [
          DashboardAlert(
            id: 'a1',
            message: '2 orçamentos aguardando resposta do cliente.',
            severity: DashboardAlertSeverity.warning,
            route: AppRoutes.quotes,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('dashboard_alerts_card')));

    expect(
      find.text('2 orçamentos aguardando resposta do cliente.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('dashboard_alerts_card')));
    await tester.pumpAndSettle();

    expect(find.text('STUB${AppRoutes.quotes}'), findsOneWidget);
  });

  testWidgets('gaveta leva a um módulo real', (tester) async {
    await pumpPhone(tester);

    await tester.tap(find.byKey(const Key('dashboard_mobile_menu')));
    await tester.pumpAndSettle();

    final clientsItem = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Clientes'),
    );
    await tester.ensureVisible(clientsItem);
    await tester.pumpAndSettle();
    await tester.tap(clientsItem);
    await tester.pumpAndSettle();

    expect(find.text('STUB${AppRoutes.clients}'), findsOneWidget);
  });

  testWidgets('barra inferior troca de aba', (tester) async {
    await pumpPhone(tester);

    final agendaTab = find.descendant(
      of: find.byKey(const Key('app_shell_bottom_bar')),
      matching: find.text('Agenda'),
    );
    await tester.tap(agendaTab.first);
    await tester.pumpAndSettle();

    expect(find.text('STUB${AppRoutes.agenda}'), findsOneWidget);
  });
}
