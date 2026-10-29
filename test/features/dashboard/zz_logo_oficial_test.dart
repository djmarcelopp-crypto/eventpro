import 'dart:io';

import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/dashboard/dashboard_screen.dart';
import 'package:eventpro/features/dashboard/models/dashboard_activity_item.dart';
import 'package:eventpro/features/dashboard/models/dashboard_operations_snapshot.dart';
import 'package:eventpro/features/dashboard/providers/dashboard_operations_provider.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/providers/company_profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// DIAGNÓSTICO VISUAL — desktop. Não é gate de regressão.
///
/// Confere que a troca do asset de logo (master oficial, sem caixa de fundo)
/// e o novo recorte não deslocam nem deformam a marca na composição aprovada.
///
///   flutter test test/features/dashboard/zz_logo_oficial_test.dart \
///     --update-goldens

DashboardOperationsSnapshot _snapshot() {
  return DashboardOperationsSnapshot(
    eventsToday: [
      AgendaOccupancy(
        id: 'occ-1',
        kind: AgendaOccupancyKind.confirmed,
        title: 'CASAMENTO ANA & JOÃO',
        start: DateTime(2026, 10, 25, 19),
        end: DateTime(2026, 10, 25, 23),
        venue: 'Espaço Vista',
        sourceQuoteId: 'q-1',
      ),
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
    alerts: const [],
    recentActivities: [
      DashboardActivityItem(
        id: 'quote-q-1',
        kind: DashboardActivityKind.quote,
        title: 'ORC-2026-0042',
        subtitle: 'Orçamento · Enviado',
        occurredAt: DateTime(2026, 10, 24, 15, 30),
        route: '/quotes/q-1',
      ),
    ],
  );
}

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dashboardOperationsProvider.overrideWith(
          (ref) => AsyncValue.data(_snapshot()),
        ),
      ],
      child: const MaterialApp(home: DashboardScreen()),
    ),
  );
  await tester.pumpAndSettle();

  ProviderScope.containerOf(
    tester.element(find.byType(DashboardScreen)),
  ).read(companyProfileProvider.notifier).hydrate(
    CompanyProfile(
      tradeName: 'MARCELO PP FESTAS & EVENTOS',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await inter.load();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await roboto.load();
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();
  });

  testWidgets('desktop 1440 — logo oficial e composição', (tester) async {
    await _pump(tester, const Size(1440, 1000));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('zz_logo_evidence/desktop_1440.png'),
    );

    // A marca oficial precisa estar montada e sem aspecto degenerado.
    final logo = find.byKey(const Key('eventpro_brand_logo_dashboard'));
    expect(logo, findsOneWidget);
    final size = tester.getSize(logo);
    final ratio = size.width / size.height;

    // ignore: avoid_print
    print('LOGO desktop w=${size.width.toStringAsFixed(1)} '
        'h=${size.height.toStringAsFixed(1)} ratio=${ratio.toStringAsFixed(3)}');

    // Desktop mantém o recorte aprovado (1660x335 => 4.955).
    expect(ratio, closeTo(1660 / 335, 0.05));

    Directory('test/features/dashboard/zz_logo_evidence').createSync(recursive: true);
    File('test/features/dashboard/zz_logo_evidence/medidas.txt').writeAsStringSync(
      'logo_w=${size.width.toStringAsFixed(1)}\n'
      'logo_h=${size.height.toStringAsFixed(1)}\n'
    'ratio=${ratio.toStringAsFixed(3)}\n'
    'esperado=${(1660 / 335).toStringAsFixed(3)}\n',
    );
  });

  testWidgets('mobile 430 — logo oficial no topo', (tester) async {
    await _pump(tester, const Size(430, 932));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('zz_logo_evidence/mobile_430.png'),
    );
    // Mobile usa o arquivo oficial INTEIRO (2172x724, arte 1837x335 no
    // centro): a caixa nunca deforma a proporção do arquivo.
    final size = tester.getSize(
      find.byKey(const Key('eventpro_brand_logo_dashboard')),
    );
    // ignore: avoid_print
    print('LOGO mobile w=${size.width.toStringAsFixed(1)} '
        'h=${size.height.toStringAsFixed(1)}');
    expect(size.width / size.height, closeTo(2172 / 724, 0.05));
  });
}
