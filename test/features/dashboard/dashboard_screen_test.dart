import 'package:eventpro/features/dashboard/dashboard_screen.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
