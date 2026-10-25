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

/// DIAGNÓSTICO VISUAL — iPhone + breakpoints Android. Não é gate de regressão.
///
/// Renderiza a Visão Geral real nos viewports de referência e exporta:
///   • o primeiro ecrã de cada viewport
///   • a extensão total do scroll (quantos ecrãs a tela exige)
///   • a posição vertical de cada bloco na ordem de leitura
///
/// Rodar com:
///   flutter test test/features/dashboard/zz_mobile_diagnostico_test.dart \
///     --update-goldens

/// Viewports de referência.
const _viewports = <String, Size>{
  /// iPhone 15 Pro Max — aparelho de homologação do Marcelo.
  'iphone_430x932': Size(430, 932),
  /// Android compacto (Galaxy A/série S mini, Moto G).
  'android_360x800': Size(360, 800),
  /// Android intermediário (Pixel 7/8).
  'android_393x852': Size(393, 852),
  /// Android grande (Pixel 8 Pro, Galaxy S Ultra).
  'android_412x915': Size(412, 915),
};

DashboardOperationsSnapshot _snapshot({bool withToday = true}) {
  final todayEvent = AgendaOccupancy(
    id: 'occ-today-1',
    kind: AgendaOccupancyKind.confirmed,
    title: 'CASAMENTO ANA & JOÃO',
    start: DateTime(2026, 10, 25, 19),
    end: DateTime(2026, 10, 25, 23),
    venue: 'Espaço Vista',
    sourceQuoteId: 'q-1',
  );

  return DashboardOperationsSnapshot(
    eventsToday: withToday ? [todayEvent] : const [],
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
      if (withToday) todayEvent,
      AgendaOccupancy(
        id: 'occ-next-1',
        kind: AgendaOccupancyKind.confirmed,
        title: 'INAUGURAÇÃO IGREJA MATRIZ',
        start: DateTime(2026, 10, 29, 17),
        end: DateTime(2026, 10, 29, 21),
        venue: 'Praça Central',
        sourceQuoteId: 'q-2',
      ),
    ],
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

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  bool withToday = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dashboardOperationsProvider.overrideWith(
          (ref) => AsyncValue.data(_snapshot(withToday: withToday)),
        ),
      ],
      child: const MaterialApp(home: DashboardScreen()),
    ),
  );
  await tester.pumpAndSettle();

  final container = ProviderScope.containerOf(
    tester.element(find.byType(DashboardScreen)),
  );
  container.read(companyProfileProvider.notifier).hydrate(
    CompanyProfile(
      tradeName: 'MARCELO PP FESTAS & EVENTOS',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    ),
  );
  await tester.pumpAndSettle();
}

/// Mede viewport, extensão e a posição de cada bloco da ordem de leitura.
String _measure(WidgetTester tester, String id) {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  final extent = position.maxScrollExtent;
  final viewport = position.viewportDimension;

  final marks = <String, Finder>{
    'Hoje': find.text('HOJE'),
    'eventoDeHoje': find.text('CASAMENTO ANA & JOÃO'),
    'Proximo': find.text('PRÓXIMO'),
    'Resumo': find.text('RESUMO DO DIA'),
    'Modulos': find.text('MÓDULOS'),
  };

  final buffer = StringBuffer()
    ..writeln('[$id] viewport=${viewport.toStringAsFixed(0)} '
        'maxScroll=${extent.toStringAsFixed(0)} '
        'total=${(extent + viewport).toStringAsFixed(0)} '
        'ecras=${((extent + viewport) / viewport).toStringAsFixed(2)}');
  for (final entry in marks.entries) {
    if (entry.value.evaluate().isEmpty) {
      buffer.writeln('  ${entry.key.padRight(14)} AUSENTE');
      continue;
    }
    final y = tester.getTopLeft(entry.value.first).dy;
    buffer.writeln('  ${entry.key.padRight(14)} '
        'y=${y.toStringAsFixed(0).padLeft(5)} '
        '(${(y / viewport).toStringAsFixed(2)} ecrãs)');
  }
  return buffer.toString();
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

  testWidgets('iPhone 430x932 — estados colapsado, expandido e vazio', (
    tester,
  ) async {
    await _pump(tester, const Size(430, 932));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('zz_mobile_evidence/01_iphone_primeiro_ecra.png'),
    );
    final report = StringBuffer()..write(_measure(tester, 'iphone_430x932'));

    // ── Expandido: 10 indicadores + 9 módulos restantes ────────────────────
    await tester.tap(find.text('Ver todos (10)'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('zz_mobile_evidence/02_iphone_resumo_expandido.png'),
    );

    await tester.scrollUntilVisible(
      find.text('MÓDULOS'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver todos (12)'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('zz_mobile_evidence/03_iphone_modulos_expandidos.png'),
    );

    final expanded = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .maxScrollExtent;
    report.write('[iphone_430x932] expandido maxScroll='
        '${expanded.toStringAsFixed(0)}\n');

    // ── Estado vazio: dia sem compromisso (árvore própria, sem herdar
    //    scroll/toggles da captura anterior) ──────────────────────────────
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _pump(tester, const Size(430, 932), withToday: false);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('zz_mobile_evidence/04_iphone_dia_livre.png'),
    );

    File('test/features/dashboard/zz_mobile_evidence/medidas.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(report.toString());
    // ignore: avoid_print
    print(report);
  });

  for (final entry in _viewports.entries) {
    if (entry.key == 'iphone_430x932') continue;
    testWidgets('${entry.key} — responsividade Android', (tester) async {
      await _pump(tester, entry.value);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('zz_mobile_evidence/05_${entry.key}.png'),
      );

      final report = _measure(tester, entry.key);
      // ignore: avoid_print
      print(report);
      File('test/features/dashboard/zz_mobile_evidence/medidas_${entry.key}.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync(report);

      // Sem overflow de layout em nenhum breakpoint.
      expect(tester.takeException(), isNull);
    });
  }
}
