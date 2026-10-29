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
  /// Rola a prancha até o alvo. A Home da referência tem quatro zonas
  /// (§2 do manual), então o bloco de compromissos só existe na árvore depois
  /// da rolagem — como no aparelho.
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

  group('mobile', () {
    testWidgets('as quatro zonas da prancha, nesta ordem', (tester) async {
      await _pump(tester);

      // A grade 3×2 de módulos abre o corpo da tela.
      final modulos = tester.getTopLeft(find.text('MÓDULOS')).dy;
      expect(
        find.byKey(const Key('dashboard_mobile_modules')),
        findsOneWidget,
      );
      expect(
        modulos,
        lessThan(430),
        reason: 'Módulos precisa aparecer no primeiro ecrã',
      );

      // Depois dela, os próximos compromissos.
      await scrollTo(tester, find.text('Próximos compromissos'));
      final proximos = tester.getTopLeft(find.text('Próximos compromissos')).dy;
      expect(modulos, lessThan(proximos));
    });

    testWidgets('a Home não tem zonas fora da referência', (tester) async {
      await _pump(tester);

      // §2 e §14: quatro zonas, nada de "Hoje", "Resumo do dia" ou "Atenção".
      expect(find.text('Hoje'), findsNothing);
      expect(find.text('Resumo do dia'), findsNothing);
      expect(find.text('Atenção'), findsNothing);
      expect(find.text('Ver detalhes'), findsNothing);
      expect(find.byKey(const Key('dashboard_mobile_kpi_grid')), findsNothing);
      expect(find.byKey(const Key('dashboard_alerts_card')), findsNothing);
      // Nem a frase de apoio ("texto explicativo", §5).
      expect(
        find.textContaining('Sua agenda está organizada'),
        findsNothing,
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

    testWidgets('compromisso aparece em Próximos compromissos', (tester) async {
      await _pump(tester);
      await scrollTo(tester, find.text('Próximos compromissos'));

      expect(find.text('CASAMENTO ANA & JOÃO'), findsOneWidget);
      // Horário e local na mesma linha secundária da prancha.
      expect(find.textContaining('19:00'), findsOneWidget);
      expect(find.textContaining('Espaço Vista'), findsOneWidget);
    });

    testWidgets('dia sem compromissos mostra o estado honesto', (tester) async {
      await _pump(tester, snapshot: _snapshot(withToday: false));
      await scrollTo(tester, find.text('Próximos compromissos'));

      expect(find.text('Nenhum compromisso hoje'), findsOneWidget);
      expect(
        find.byKey(const Key('dashboard_mobile_upcoming_empty')),
        findsOneWidget,
      );
    });

    testWidgets('grade: seis módulos, na ordem da prancha', (tester) async {
      await _pump(tester);

      // §11: linha 1 Clientes | Catálogo | Orçamentos,
      //      linha 2 Contratos | Agenda | Financeiro.
      for (final modulo in const [
        'Clientes',
        'Catálogo',
        'Orçamentos',
        'Contratos',
        'Agenda',
        'Financeiro',
      ]) {
        expect(find.text(modulo), findsOneWidget, reason: 'módulo $modulo');
      }

      // Fora do shell não há gaveta para abrir, então a ação do título some em
      // vez de virar botão morto — dentro do app ela abre o índice completo.
      expect(find.byKey(const Key('dashboard_mobile_modules')), findsOne);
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
