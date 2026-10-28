import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/dashboard/models/dashboard_alert.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/dashboard/widgets/dashboard_mobile_overview.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// MEDIDOR da distribuição vertical — mesma configuração da captura
/// (dois compromissos, uma pendência e o nome da casa) para conferir bloco a
/// bloco contra a prancha oficial.
Future<ByteData> _materialIconsBytes() async {
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  for (final c in [
    '${sdk.path}/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '/usr/local/share/flutter/bin/cache/artifacts/material_fonts/'
        'MaterialIcons-Regular.otf',
  ]) {
    final f = File(c);
    if (f.existsSync()) return ByteData.view((await f.readAsBytes()).buffer);
  }
  throw StateError('MaterialIcons-Regular.otf nao encontrado');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await inter.load();
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();
    final icons = FontLoader('MaterialIcons')..addFont(_materialIconsBytes());
    await icons.load();
  });

  testWidgets('MEDIDOR vertical 430x932', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    AgendaOccupancy occ(String id, String title, DateTime start, String? venue) =>
        AgendaOccupancy(
          id: id,
          kind: AgendaOccupancyKind.confirmed,
          title: title,
          start: start,
          end: start.add(const Duration(hours: 3)),
          venue: venue,
          sourceQuoteId: 'q-$id',
        );

    final d1 = DateTime(2026, 10, 27, 14);
    final d2 = DateTime(2026, 10, 27, 18);

    final snapshot = DashboardOperationsSnapshot(
      eventsToday: [
        occ('a', 'CASAMENTO ANA & JOÃO', d1, 'Espaço Vista'),
        occ('b', 'INAUGURAÇÃO IGREJA MATRIZ', d2, 'Praça Central'),
      ],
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
      alerts: const [
        DashboardAlert(
          id: 'x',
          message: 'Contrato aguardando assinatura',
          severity: DashboardAlertSeverity.warning,
        ),
      ],
      recentActivities: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardOperationsProvider.overrideWith(
            (ref) => AsyncValue.data(snapshot),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: DashboardMobileOverview(
              snapshot: snapshot,
              companyLine: 'MARCELO PP FESTAS & EVENTOS',
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();

    void at(String name, Finder f) {
      if (f.evaluate().isEmpty) {
        debugPrint('MED $name = AUSENTE');
        return;
      }
      final r = tester.getRect(f.first);
      debugPrint(
        'MED $name top=${r.top.toStringAsFixed(1)} '
        'bottom=${r.bottom.toStringAsFixed(1)} h=${r.height.toStringAsFixed(1)}',
      );
    }

    at('logo', find.byKey(const Key('eventpro_brand_logo_dashboard')));
    at('greeting', find.text('Boa noite,'));
    at('name', find.text('Marcelo.'));
    at('clima', find.byKey(const Key('dashboard_mobile_weather')));
    at('support', find.text('Tudo pronto para o próximo evento?'));
    at('hoje', find.text('Hoje'));
    at('card1', find.byKey(const Key('dashboard_mobile_today_event_a')));
    at('card2', find.byKey(const Key('dashboard_mobile_today_event_b')));
    at('resumoLabel', find.text('Resumo do dia'));
    at('resumoCard', find.byKey(const Key('dashboard_mobile_kpi_card')));
    at('atencaoLabel', find.text('Atenção'));
    at('alerta', find.byKey(const Key('dashboard_mobile_alerts')));

    await expectLater(
      find.byType(DashboardMobileOverview),
      matchesGoldenFile('shots_vertical/medidor_430x932.png'),
    );
    tester.takeException();
  });
}
