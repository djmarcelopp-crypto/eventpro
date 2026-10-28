import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/dashboard/dashboard_screen.dart';
import 'package:eventpro/features/dashboard/models/dashboard_alert.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Visão Geral — composição MOBILE da prancha oficial.
///
/// Garante que no iPhone (430×932) a ordem e o conteúdo são os da referência
/// (`Painel premium de eventos OPPERPRO.png`): marca → saudação e clima → apoio
/// → HOJE → RESUMO DO DIA → ATENÇÃO, sem bloco de acesso rápido, e que a
/// composição de desktop aprovada continua intacta.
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

const _alertWithRoute = DashboardAlert(
  id: 'alert-contract',
  message: 'Contrato do CASAMENTO ANA & JOÃO aguardando assinatura',
  severity: DashboardAlertSeverity.warning,
  route: '/contracts',
);

const _alertWithoutRoute = DashboardAlert(
  id: 'alert-equipment',
  message: '3 equipamentos indisponíveis para o fim de semana',
  severity: DashboardAlertSeverity.info,
);

DashboardOperationsSnapshot _snapshot({
  bool withAlerts = true,
  bool withToday = true,
}) {
  return DashboardOperationsSnapshot(
    eventsToday: withToday
        ? [_occ('today', 'CASAMENTO ANA & JOÃO', _today, 'Espaço Vista')]
        : const [],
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
    upcomingEvents: const [],
    latestContracts: const [],
    latestInvoices: const [],
    alerts: withAlerts ? const [_alertWithRoute] : const [],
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
    testWidgets('ordem da prancha: Hoje → Resumo do dia → Atenção', (
      tester,
    ) async {
      await _pump(tester);

      final hoje = tester.getTopLeft(find.text('Hoje')).dy;
      final resumo = tester.getTopLeft(find.text('Resumo do dia')).dy;
      final atencao = tester.getTopLeft(find.text('Atenção')).dy;

      expect(hoje, lessThan(resumo));
      expect(resumo, lessThan(atencao));
      // A linha do tempo de hoje abre no primeiro ecrã, como na prancha.
      expect(
        hoje,
        lessThan(400),
        reason: 'Hoje precisa aparecer no primeiro ecrã',
      );
    });

    testWidgets('cabeçalho: lockup oficial completo e menu', (tester) async {
      await _pump(tester);

      // O asset é o lockup (engrenagem + lettering + assinatura), nunca o
      // lettering remontado em texto.
      expect(
        find.byKey(const Key('eventpro_brand_logo_dashboard')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('dashboard_mobile_menu')), findsOneWidget);
    });

    testWidgets('compromisso de hoje aparece na linha do tempo', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('CASAMENTO ANA & JOÃO'), findsOneWidget);
      expect(find.text('Espaço Vista'), findsOneWidget);
      // Horário em coluna própria: início forte e fim discreto.
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('22:00'), findsOneWidget);

      final y = tester.getTopLeft(find.text('CASAMENTO ANA & JOÃO')).dy;
      expect(y, lessThan(873), reason: 'visível sem rolar');
    });

    testWidgets('dia sem compromissos mostra o estado honesto', (tester) async {
      await _pump(tester, snapshot: _snapshot(withToday: false));

      expect(find.text('Nenhum compromisso hoje'), findsOneWidget);
      expect(
        find.byKey(const Key('dashboard_mobile_today_empty')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('dashboard_mobile_today')), findsNothing);
    });

    testWidgets('resumo: três indicadores e os dez na expansão', (
      tester,
    ) async {
      await _pump(tester);

      // Resumo recolhido: os TRÊS indicadores da prancha.
      expect(find.byKey(const Key('dashboard_mobile_kpi_grid')), findsOne);
      expect(find.byKey(const Key('dashboard_mobile_kpi_events')), findsOne);
      expect(find.byKey(const Key('dashboard_mobile_kpi_quotes')), findsOne);
      expect(find.byKey(const Key('dashboard_mobile_kpi_revenue')), findsOne);

      // Secundários: fora da árvore enquanto recolhidos.
      expect(
        find.byKey(const Key('dashboard_kpi_contracts_waiting')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_vehicles_unavailable')),
        findsNothing,
      );

      await tester.tap(find.text('Ver detalhes'));
      await tester.pumpAndSettle();

      // Os dez voltam — nenhum indicador foi perdido.
      expect(
        find.byKey(const Key('dashboard_kpi_contracts_waiting')),
        findsOne,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_received_revenue')),
        findsOne,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_issued_invoices')),
        findsOne,
      );
      expect(find.byKey(const Key('dashboard_kpi_team_unavailable')), findsOne);
      expect(find.byKey(const Key('dashboard_kpi_events_week')), findsOne);
      expect(
        find.byKey(const Key('dashboard_kpi_equipment_unavailable')),
        findsOne,
      );
      expect(
        find.byKey(const Key('dashboard_kpi_vehicles_unavailable')),
        findsOne,
      );
      expect(find.text('Ocultar'), findsOneWidget);

      // E o recolhimento devolve a prancha como estava.
      await tester.tap(find.text('Ocultar'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('dashboard_kpi_contracts_waiting')),
        findsNothing,
      );
      expect(find.text('Ver detalhes'), findsOneWidget);
    });

    testWidgets('atenção lista a pendência real e mostra "Ver todas"', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('Atenção'), findsOneWidget);
      expect(
        find.textContaining('Contrato do CASAMENTO ANA & JOÃO'),
        findsOneWidget,
      );
      // A ação vem da rota declarada pela própria pendência.
      expect(find.text('Ver todas'), findsOneWidget);
    });

    testWidgets('sem pendências, a seção Atenção não aparece', (tester) async {
      await _pump(tester, snapshot: _snapshot(withAlerts: false));

      expect(find.text('Atenção'), findsNothing);
      expect(find.text('Ver todas'), findsNothing);
      // O resto da prancha continua inteiro.
      expect(find.text('Hoje'), findsOneWidget);
      expect(find.text('Resumo do dia'), findsOneWidget);
    });

    testWidgets('pendência sem rota não inventa "Ver todas"', (tester) async {
      await _pump(
        tester,
        snapshot: DashboardOperationsSnapshot(
          eventsToday: _snapshot().eventsToday,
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
          upcomingEvents: const [],
          latestContracts: const [],
          latestInvoices: const [],
          alerts: const [_alertWithoutRoute],
          recentActivities: const [],
        ),
      );

      expect(find.text('Atenção'), findsOneWidget);
      expect(find.textContaining('3 equipamentos'), findsOneWidget);
      expect(find.text('Ver todas'), findsNothing);
    });

    testWidgets('não tem bloco de Acesso rápido — atalhos vivem na barra', (
      tester,
    ) async {
      await _pump(tester);

      // A Home da prancha não repete atalhos: eles são a barra inferior.
      expect(find.text('ACESSO RÁPIDO'), findsNothing);
      expect(find.text('ACESSO RAPIDO'), findsNothing);
      expect(
        find.byKey(const Key('dashboard_mobile_quick_access')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('dashboard_mobile_module_grid')),
        findsNothing,
      );

      // Nem os atalhos de ação do desktop.
      for (final label in [
        'Novo Orçamento',
        'Novo Cliente',
        'Novo Evento',
        'Adicionar Equipamento',
        'Ver Agenda',
      ]) {
        expect(find.text(label), findsNothing, reason: 'atalho $label');
      }
    });

    testWidgets('a prancha não repete "Próximo evento" nem atividades', (
      tester,
    ) async {
      await _pump(tester);

      // O próximo compromisso já está na linha do tempo de hoje; o histórico
      // vive na Agenda e no Financeiro.
      expect(find.text('PRÓXIMO EVENTO'), findsNothing);
      expect(find.text('Próximo evento'), findsNothing);
      expect(find.text('ÚLTIMAS ATIVIDADES'), findsNothing);
      expect(find.text('Últimas atividades'), findsNothing);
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
