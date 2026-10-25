import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/dashboard/dashboard_screen.dart';
import 'package:eventpro/features/dashboard/models/dashboard_activity_item.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

DashboardOperationsSnapshot _snapshot({
  List<AgendaOccupancy> upcoming = const [],
  List<DashboardActivityItem> activities = const [],
}) {
  return DashboardOperationsSnapshot(
    eventsToday: const [],
    eventsThisWeek: const [],
    agendaNextDays: const [],
    pendingQuotes: const [],
    contractsAwaitingSignature: const [],
    issuedInvoices: const [],
    plannedRevenueCents: 0,
    receivedRevenueCents: 0,
    unavailableEquipmentCount: 0,
    unavailableTeamCount: 0,
    unavailableVehicleCount: 0,
    upcomingEvents: upcoming,
    latestContracts: const [],
    latestInvoices: const [],
    alerts: const [],
    recentActivities: activities,
  );
}

Future<void> _pumpDashboard(
  WidgetTester tester,
  DashboardOperationsSnapshot snapshot, {
  Size size = const Size(1440, 1000),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dashboardOperationsProvider.overrideWith(
          (ref) => AsyncValue.data(snapshot),
        ),
      ],
      child: const MaterialApp(home: DashboardScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows operations KPIs and modules first', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardOperationsProvider.overrideWith(
            (ref) => const AsyncValue.data(DashboardOperationsSnapshot.empty),
          ),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
      findsOneWidget,
    );
    expect(find.text('Módulos'), findsOneWidget);
    expect(find.text('Visão Geral'), findsOneWidget);
    expect(find.byKey(const Key('dashboard_kpi_grid')), findsOneWidget);
    expect(find.byKey(const Key('dashboard_kpi_events_today')), findsOneWidget);
    expect(find.byKey(const Key('dashboard_alerts_card')), findsNothing);
    expect(find.text('Alertas operacionais'), findsNothing);
    expect(find.text('Agenda dos próximos dias'), findsNothing);
    expect(find.text('Próximos eventos'), findsNothing);
    expect(find.text('Últimos contratos'), findsNothing);
    expect(find.text('Últimos faturamentos'), findsNothing);
    expect(find.text('Atividades recentes'), findsNothing);
    expect(find.text('Clientes'), findsOneWidget);
  });

  testWidgets('FASE 5: card Lotes Operacionais não aparece no grid', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardOperationsProvider.overrideWith(
            (ref) => const AsyncValue.data(DashboardOperationsSnapshot.empty),
          ),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Módulos'), findsOneWidget);
    expect(find.text('Lotes Operacionais'), findsNothing);
    // A grade contém o módulo Operações no grupo operacional.
    expect(find.text('Operações'), findsOneWidget);
    // Os demais módulos permanecem.
    expect(find.text('Clientes'), findsOneWidget);
    expect(find.text('Orçamentos'), findsOneWidget);
    expect(find.text('Contratos'), findsOneWidget);
    expect(find.text('Logística'), findsOneWidget);
    expect(find.text('Configurações'), findsOneWidget);
  });

  testWidgets('grade de módulos segue a ordem aprovada', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1200));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardOperationsProvider.overrideWith(
            (ref) => const AsyncValue.data(DashboardOperationsSnapshot.empty),
          ),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final order = <String>[
      'Clientes',
      'Catálogo',
      'Orçamentos',
      'Contratos',
      'Agenda',
      'Financeiro',
      'Estoque',
      'Equipe',
      'Operações',
      'Logística',
      'Configurações',
    ];

    final topLefts = <String, Offset>{};
    for (final label in order) {
      final center = tester.getCenter(find.text(label).first);
      topLefts[label] = center;
    }

    // Cada módulo deve aparecer à direita ou abaixo do anterior na leitura
    // natural da grade (ordem de leitura).
    for (var i = 1; i < order.length; i++) {
      final previous = topLefts[order[i - 1]]!;
      final current = topLefts[order[i]]!;
      final movesForward =
          (current.dy > previous.dy) ||
          (current.dy == previous.dy && current.dx > previous.dx);
      expect(
        movesForward,
        isTrue,
        reason:
            '${order[i - 1]} deve vir antes de ${order[i]} na leitura da grade',
      );
    }
  });

  testWidgets('módulos usam grade de 4 colunas na composição aprovada', (
    tester,
  ) async {
    await _pumpDashboard(tester, DashboardOperationsSnapshot.empty);

    final firstRow = ['Clientes', 'Catálogo', 'Orçamentos', 'Contratos'];
    final dys = [
      for (final label in firstRow) tester.getTopLeft(find.text(label)).dy,
    ];
    expect(
      dys.toSet().length,
      1,
      reason: 'os 4 primeiros módulos na mesma linha',
    );
    expect(
      tester.getTopLeft(find.text('Agenda')).dy,
      greaterThan(dys.first),
      reason: 'o 5º módulo inicia a segunda linha',
    );
  });

  testWidgets('atalhos rápidos e painéis usam apenas o layout existente', (
    tester,
  ) async {
    await _pumpDashboard(tester, DashboardOperationsSnapshot.empty);

    for (final label in [
      'Novo Orçamento',
      'Novo Cliente',
      'Novo Evento',
      'Adicionar Equipamento',
      'Ver Agenda',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'atalho $label');
    }

    expect(find.byKey(const Key('dashboard_quick_actions')), findsOneWidget);
    expect(find.byKey(const Key('dashboard_upcoming_panel')), findsOneWidget);
    expect(find.byKey(const Key('dashboard_activity_panel')), findsOneWidget);
    expect(find.text('Próximos compromissos'), findsOneWidget);
    expect(find.text('Últimas atividades'), findsOneWidget);
    expect(find.text('Resumo do dia'), findsOneWidget);

    // Estado vazio explícito — nunca dados demonstrativos.
    expect(find.text('Nenhum compromisso agendado'), findsOneWidget);
    expect(find.text('Nenhuma atividade recente'), findsOneWidget);
  });

  testWidgets('painéis exibem dados reais quando existem', (tester) async {
    final snapshot = _snapshot(
      upcoming: [
        AgendaOccupancy(
          id: 'occupancy-1',
          kind: AgendaOccupancyKind.confirmed,
          title: 'Casamento Ana & João',
          start: DateTime(2026, 11, 14, 19),
          end: DateTime(2026, 11, 14, 23),
          venue: 'Espaço Vista',
          sourceQuoteId: 'quote-1',
        ),
      ],
      activities: [
        DashboardActivityItem(
          id: 'quote-quote-1',
          kind: DashboardActivityKind.quote,
          title: 'ORC-2026-0042',
          subtitle: 'Orçamento · Enviado',
          occurredAt: DateTime(2026, 10, 21, 15, 30),
          route: '/quotes/quote-1',
        ),
      ],
    );

    await _pumpDashboard(tester, snapshot);

    expect(find.text('Casamento Ana & João'), findsOneWidget);
    expect(find.textContaining('Espaço Vista'), findsOneWidget);
    expect(find.text('ORC-2026-0042'), findsOneWidget);
    expect(find.text('Nenhum compromisso agendado'), findsNothing);
    expect(find.text('Nenhuma atividade recente'), findsNothing);
  });
}
