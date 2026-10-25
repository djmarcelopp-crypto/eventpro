import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/dashboard/dashboard_screen.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// D3 — composição mobile da Visão Geral.
///
/// Garante que no iPhone (430x932) a informação é priorizada por uso, que nada
/// foi removido e que a composição de desktop aprovada continua intacta.

const _iphone = Size(430, 932);
const _desktop = Size(1440, 1000);

AgendaOccupancy _occ(String id, String title, DateTime start, String? venue) {
  return AgendaOccupancy(
    id: id,
    kind: AgendaOccupancyKind.confirmed,
    title: title,
    start: start,
    end: start.add(const Duration(hours: 3)),
    venue: venue,
    sourceQuoteId: 'q-$id',
  );
}

final _today = DateTime(2026, 10, 25, 19);
final _future = DateTime(2026, 10, 29, 17);

DashboardOperationsSnapshot _snapshot() {
  return DashboardOperationsSnapshot(
    eventsToday: [_occ('today', 'CASAMENTO ANA & JOÃO', _today, 'Espaço Vista')],
    eventsThisWeek: const [],
    agendaNextDays: const [],
    pendingQuotes: const [],
    contractsAwaitingSignature: const [],
    issuedInvoices: const [],
    plannedRevenueCents: 4850000,
    receivedRevenueCents: 2100000,
    unavailableEquipmentCount: 3,
    unavailableTeamCount: 1,
    unavailableVehicleCount: 2,
    upcomingEvents: [
      _occ('today', 'CASAMENTO ANA & JOÃO', _today, 'Espaço Vista'),
      _occ('next', 'INAUGURAÇÃO IGREJA MATRIZ', _future, 'Praça Central'),
    ],
    latestContracts: const [],
    latestInvoices: const [],
    alerts: const [],
    recentActivities: const [],
  );
}

Future<void> _pump(
  WidgetTester tester, {
  Size size = _iphone,
  DashboardOperationsSnapshot? snapshot,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dashboardOperationsProvider.overrideWith(
          (ref) => AsyncValue.data(snapshot ?? _snapshot()),
        ),
      ],
      child: const MaterialApp(home: DashboardScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('mobile', () {
    testWidgets('Hoje vem antes de Módulos e de Resumo', (tester) async {
      await _pump(tester);

      final hojeY = tester.getTopLeft(find.text('HOJE')).dy;
      final proximoY = tester.getTopLeft(find.text('PRÓXIMO')).dy;
      final resumoY = tester.getTopLeft(find.text('RESUMO DO DIA')).dy;

      expect(hojeY, lessThan(proximoY));
      expect(proximoY, lessThan(resumoY));
      // A agenda do dia deve caber na primeira tela (viewport = 873).
      expect(
        hojeY,
        lessThan(873 / 2),
        reason: 'Hoje precisa aparecer na metade superior do primeiro ecrã',
      );
    });

    testWidgets('compromisso de hoje aparece no primeiro ecrã', (tester) async {
      await _pump(tester);

      expect(find.text('CASAMENTO ANA & JOÃO'), findsOneWidget);
      final y = tester
          .getTopLeft(find.text('CASAMENTO ANA & JOÃO'))
          .dy;
      expect(y, lessThan(873), reason: 'visível sem rolar');
    });

    testWidgets('Próximo não repete um evento já listado em Hoje', (
      tester,
    ) async {
      await _pump(tester);

      // O snapshot inclui o evento de hoje também em upcomingEvents; o cartão
      // "Próximo" deve pular esse e mostrar o seguinte.
      expect(find.text('INAUGURAÇÃO IGREJA MATRIZ'), findsOneWidget);
      expect(
        find.text('CASAMENTO ANA & JOÃO'),
        findsOneWidget,
        reason: 'o evento de hoje aparece uma única vez, em Hoje',
      );
    });

    testWidgets('3 indicadores essenciais visíveis, os outros 7 recolhidos', (
      tester,
    ) async {
      await _pump(tester);

      // Essenciais.
      expect(find.byKey(const Key('dashboard_kpi_pending_quotes')), findsOne);
      expect(find.byKey(const Key('dashboard_kpi_contracts_waiting')), findsOne);
      expect(find.byKey(const Key('dashboard_kpi_issued_invoices')), findsOne);

      // Secundários: fora da árvore enquanto recolhidos.
      expect(find.byKey(const Key('dashboard_kpi_planned_revenue')), findsNothing);
      expect(
        find.byKey(const Key('dashboard_kpi_received_revenue')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_vehicles_unavailable')),
        findsNothing,
      );

      await tester.tap(find.text('Ver todos (10)'));
      await tester.pumpAndSettle();

      // Os 7 voltam — nenhum indicador foi perdido.
      expect(
        find.byKey(const Key('dashboard_kpi_planned_revenue')),
        findsOne,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_received_revenue')),
        findsOne,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_vehicles_unavailable')),
        findsOne,
      );
      expect(find.text('Ocultar'), findsOneWidget);
    });

    testWidgets('nenhum atalho duplicando módulos na Home mobile', (
      tester,
    ) async {
      await _pump(tester);

      // Os 5 atalhos de ação do desktop não existem no mobile.
      for (final label in [
        'Novo Orçamento',
        'Novo Cliente',
        'Novo Evento',
        'Adicionar Equipamento',
        'Ver Agenda',
      ]) {
        expect(find.text(label), findsNothing, reason: 'atalho $label');
      }

      // A antiga faixa de acesso rápido também não: ela duplicava os módulos.
      expect(
        find.byKey(const Key('dashboard_mobile_quick_access')),
        findsNothing,
      );
      expect(find.text('ACESSO RÁPIDO'), findsNothing);
    });

    testWidgets('os 12 módulos seguem acessíveis a partir da Home', (
      tester,
    ) async {
      await _pump(tester);

      // Recolhido: 2 linhas de módulos já visíveis, sem passo extra.
      expect(
        find.byKey(const Key('dashboard_mobile_module_grid')),
        findsOneWidget,
      );
      expect(find.text('Clientes'), findsOneWidget);
      expect(find.text('Orçamentos'), findsOneWidget);
      expect(find.text('Financeiro'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('MÓDULOS'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver todos (12)'));
      await tester.pumpAndSettle();

      // Os 12 na árvore — nenhum módulo perdido com a remoção dos atalhos.
      for (final label in [
        'Clientes',
        'Catálogo',
        'Orçamentos',
        'Agenda',
        'Financeiro',
        'Estoque',
        'Equipe',
        'Operações',
        'Logística',
        'Visualização',
        'Contratos',
        'Configurações',
      ]) {
        expect(find.text(label), findsOneWidget, reason: 'módulo $label');
      }
    });

    testWidgets('módulo navega para a rota correta', (tester) async {
      await tester.binding.setSurfaceSize(_iphone);
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      // Router mínimo e real: prova que o toque dispara a rota correta.
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/financial',
            builder: (_, _) => const Scaffold(body: Text('FINANCEIRO_ABERTO')),
          ),
          GoRoute(
            path: '/clients',
            builder: (_, _) => const Scaffold(body: Text('CLIENTES_ABERTO')),
          ),
          GoRoute(
            path: '/quotes',
            builder: (_, _) => const Scaffold(body: Text('ORCAMENTOS_ABERTO')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardOperationsProvider.overrideWith(
              (ref) => AsyncValue.data(_snapshot()),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Rola até os módulos: eles são agora o único caminho de navegação.
      await tester.scrollUntilVisible(
        find.text('Financeiro'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Financeiro'));
      await tester.pumpAndSettle();
      expect(find.text('FINANCEIRO_ABERTO'), findsOneWidget);
    });
  });

  group('desktop preservado', () {
    testWidgets('1440 mantém a composição aprovada', (tester) async {
      await _pump(tester, size: _desktop);

      // Marca, atalhos e grade de módulos como antes.
      expect(
        find.byKey(const Key('eventpro_brand_logo_dashboard')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('dashboard_quick_actions')), findsOneWidget);
      expect(find.text('Novo Orçamento'), findsOneWidget);
      expect(find.text('Ver Agenda'), findsOneWidget);
      expect(find.text('Módulos'), findsOneWidget);

      // A composição mobile NÃO é usada.
      expect(
        find.byKey(const Key('dashboard_mobile_quick_access')),
        findsNothing,
      );
      expect(find.text('ACESSO RÁPIDO'), findsNothing);
      expect(find.text('HOJE'), findsNothing);

      // Os 10 indicadores e os painéis seguem na tela.
      expect(find.byKey(const Key('dashboard_kpi_grid')), findsOneWidget);
      expect(
        find.byKey(const Key('dashboard_kpi_planned_revenue')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('dashboard_bottom_panels')), findsOneWidget);

      // 4 colunas na primeira linha.
      final dys = [
        for (final l in ['Clientes', 'Catálogo', 'Orçamentos', 'Contratos'])
          tester.getTopLeft(find.text(l)).dy,
      ];
      expect(dys.toSet().length, 1);
    });
  });
}
