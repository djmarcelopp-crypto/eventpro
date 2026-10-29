import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell_shortcuts.dart';
import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/main.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/fake_quote_repository.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';
import '../features/settings/fakes/fake_company_profile_repository.dart';

/// HARNESS DE CAPTURA — VISÃO GERAL MOBILE com a composição da referência.
///
/// Sobe o `EventProApp` real e alimenta os repositórios com DOIS compromissos
/// de hoje vindos de orçamentos (título, local e endereço reais do modelo) e com
/// uma leitura de clima injetada pela MESMA porta (`AgendaWeatherPort`) que o
/// app usa em produção. Nada de conteúdo ilustrativo dentro do widget.
///
/// Rodar com:
///   flutter test test/evidence/visao_geral_mobile_shots_test.dart --update-goldens
class _FixedWeatherPort implements AgendaWeatherPort {
  const _FixedWeatherPort();

  @override
  Future<AgendaWeatherResult> read() async {
    final now = DateTime.now();
    return AgendaWeatherResult(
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
          for (var h = 0; h < 8; h++)
            AgendaWeatherHour(hour: (now.hour + h) % 24, temperatureC: 24 + h),
        ],
        observedAt: now,
      ),
      failure: AgendaWeatherFailure.none,
    );
  }
}

Quote _quote({
  required String id,
  required String number,
  required String eventName,
  required String venue,
  required String address,
  required String start,
  required String end,
  required DateTime day,
  required int totalCents,
}) {
  return Quote(
    id: id,
    number: number,
    status: QuoteStatus.approved,
    clientSnapshot: QuoteClientSnapshot(
      sourceClientId: 'client-$id',
      type: QuoteClientType.individual,
      displayName: 'Cliente $id',
      phone: '11999990000',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: eventName,
      date: day,
      startTime: start,
      endTime: end,
      venueName: venue,
      addressSummary: address,
    ),
    items: const [],
    subtotalCents: totalCents,
    discountCents: 0,
    freightCents: 0,
    totalCents: totalCents,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.approved,
        changedAt: day,
      ),
    ],
    createdAt: day,
    updatedAt: day,
  );
}

Widget _app({bool seedEvents = true, bool longName = false}) {
  final today = DateTime.now();
  final quotes = [
    _quote(
      id: '1',
      number: 'ORC-2026-0001',
      eventName: 'Evento Corporativo',
      venue: 'Espaço Villa',
      address: 'Av. Paulista, 1200',
      start: '14:00',
      end: '18:00',
      day: DateTime(today.year, today.month, today.day),
      totalCents: 1250000,
    ),
    _quote(
      id: '2',
      number: 'ORC-2026-0002',
      eventName: 'Casamento Mariana e Rafael',
      venue: 'Villa Garden',
      address: 'Estrada do Sol, 45',
      start: '20:00',
      end: '23:30',
      day: DateTime(today.year, today.month, today.day),
      totalCents: 3840000,
    ),
  ];

  final profile = CompanyProfile(
    tradeName: longName
        ? 'Empreendimentos Marcelo PP Festas & Eventos'
        : 'Marcelo PP Festas & Eventos',
    createdAt: today,
    updatedAt: today,
  );

  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) {
        final database = AppDatabase.open(executor: NativeDatabase.memory());
        ref.onDispose(database.close);
        return database;
      }),
      ...clientRepositoryOverrides(),
      ...companyProfileRepositoryOverrides(
        repository: FakeCompanyProfileRepository(initialProfile: profile),
      ),
      ...catalogRepositoryOverrides(),
      ...contractBootstrapOverrides(),
      ...quoteRepositoryOverrides(
        repository: FakeQuoteRepository(
          initialQuotes: seedEvents ? quotes : const [],
        ),
      ),
      ...agendaBlockRepositoryOverrides(),
      ...financialRepositoryOverrides(),
      agendaWeatherPortProvider.overrideWithValue(const _FixedWeatherPort()),
      appShellShortcutsStoreProvider.overrideWithValue(_MemoryShortcutsStore()),
    ],
    child: const EventProApp(),
  );
}

class _MemoryShortcutsStore extends AppShellShortcutsStore {
  List<String> _routes = List.of(defaultAppShellShortcutRoutes);

  @override
  Future<AppShellShortcutsPreference> read() async =>
      AppShellShortcutsPreference(List.of(_routes));

  @override
  Future<void> write(AppShellShortcutsPreference preference) async {
    _routes = List.of(preference.routes);
  }
}

Future<void> _boot(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  bool seedEvents = true,
  bool longName = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(_app(seedEvents: seedEvents, longName: longName));
  await tester.pumpAndSettle();
  // Imagens são decodificadas fora do "pump": sem esperar o `ImageStream`, o
  // golden registra o placeholder (o quadrado) no lugar da marca. Aqui os
  // assets reais são decodificados antes do clique.
  await tester.runAsync(() async {
    final context = tester.element(find.byType(MaterialApp));
    for (final asset in const [
      'assets/branding/opper_pro/opper_pro_wordmark.png',
      'assets/branding/opper_pro/opper_pro_lockup.png',
      // Lockup metálico oficial da Home mobile (o que a prancha usa).
      'assets/branding/opper_pro/opper_pro_lockup_metal.png',
    ]) {
      await precacheImage(AssetImage(asset), context);
    }
  });
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('login_entrar')));
  await tester.pumpAndSettle();
}

/// Boot pronto para diagnóstico externo (mesma composição da captura).
Future<void> debugBoot430(WidgetTester tester) async {
  await _boot(tester, const Size(430, 932));
  await _settle(tester);
}

/// Boot em qualquer largura — usado pelos harness de conferência
/// (375 / 390 / 430) e pela medição de textos.
Future<void> debugBoot(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  bool seedEvents = true,
}) async {
  await _boot(
    tester,
    size,
    textScale: textScale,
    seedEvents: seedEvents,
  );
  await _settle(tester);
}

/// Boot com o nome fantasia real longo (o caso do aparelho: a saudação
/// dourada era cortada em "Empre…").
Future<void> debugBootLongName(WidgetTester tester, {Size? size}) async {
  await _boot(tester, size ?? const Size(430, 932), longName: true);
  await _settle(tester);
}

Future<void> _shot(WidgetTester tester, String name) async {  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_visao_geral/$name.png'),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await inter.load();
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await roboto.load();

    // ÍCONES: a fonte MaterialIcons vem do SDK (o app a inclui via
    // `uses-material-design`), mas o ambiente de teste NÃO a carrega sozinho —
    // sem isto, todo `Icons.*` (clima, menu, pino, destinos) vira quadrado.
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final file = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (file.existsSync()) {
        final icons = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        await icons.load();
      }
    }
  });

  testWidgets('430x932 — Painel com dois compromissos', (tester) async {
    await _boot(tester, const Size(430, 932));
    await _settle(tester);
    await _shot(tester, '01_visao_geral_topo_430x932');

    // Compromissos reais, com local — nada substituído. A linha apresenta o
    // título na grafia do dado (como na prancha) e o horário com o local.
    expect(find.text('Evento Corporativo'), findsOneWidget);
    expect(find.text('Casamento Mariana e Rafael'), findsOneWidget);
    expect(find.textContaining('Espaço Villa'), findsOneWidget);
    expect(find.textContaining('Villa Garden'), findsOneWidget);

    // Clima funcional restaurado no painel.
    expect(find.byKey(const Key('dashboard_mobile_weather')), findsOneWidget);
    expect(find.text('28°'), findsOneWidget);
    expect(find.text('São Paulo - SP'), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('dashboard_mobile_scroll')),
      const Offset(0, -220),
    );
    await _settle(tester);
    await _shot(tester, '02_visao_geral_rolado_430x932');
  });

  testWidgets('430x932 — estado vazio (sem compromissos)', (tester) async {
    await _boot(tester, const Size(430, 932), seedEvents: false);
    await _settle(tester);
    await _shot(tester, '04_visao_geral_sem_compromissos_430x932');
    expect(find.text('Nenhum compromisso hoje'), findsOneWidget);
  });

  testWidgets('430x932 — fonte ampliada (acessibilidade 1,3x)', (tester) async {
    await _boot(tester, const Size(430, 932), textScale: 1.3);
    await _settle(tester);
    await _shot(tester, '03_visao_geral_fonte_130_430x932');

    // Garantia da correção: cada linha de horário/local ocupa UMA linha, mesmo
    // com a fonte do sistema ampliada.
    final lines = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .where((d) => RegExp(r'^\d{2}:\d{2}').hasMatch(d))
        .toList();
    expect(lines, isNotEmpty, reason: 'o painel deve exibir horários');
    for (final line in lines) {
      final size = tester.getSize(find.text(line).first);
      expect(
        size.height,
        lessThan(40),
        reason: 'horário "$line" não pode quebrar linha',
      );
    }
  });
}
