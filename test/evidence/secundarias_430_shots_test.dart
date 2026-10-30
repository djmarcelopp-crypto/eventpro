// HARNESS DE EVIDÊNCIA — TELAS SECUNDÁRIAS EM 430×932.
//
// Sobe o `EventProApp` REAL (mesmo shell, mesma barra inferior aprovada da
// Home) com dados em memória e captura as seis telas de módulo no iPhone de
// projeto da referência (430×932), com área segura (44 topo / 34 base).
//
// Além das imagens, o harness MEDE o que o olho cansaria de conferir:
//   * todo texto cortado por reticências ou fora da tela;
//   * toda linha de texto que quebra em mais de uma linha;
//   * a geometria dos blocos-chave (para conferir espaçamento e colisão com a
//     barra inferior).
//
// Rodar (e regravar as prévias):
//   flutter test test/evidence/secundarias_430_shots_test.dart --update-goldens
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell_shortcuts.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/catalog/catalog_category.dart';
import 'package:eventpro/features/catalog/catalog_item_type.dart';
import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/catalog/models/catalog_package_component.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/models/client_address.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/financial/models/financial_category.dart';
import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/agenda/fakes/fake_agenda_block_repository.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/catalog/fakes/fake_catalog_repository.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/clients/fakes/fake_client_repository.dart';
import '../features/contracts/contracts_test_helpers.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/contracts/fakes/fake_contract_repository.dart';
import '../features/financial/fakes/fake_financial_category_repository.dart';
import '../features/financial/fakes/fake_financial_entry_repository.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/fake_quote_repository.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';
import '../features/settings/fakes/fake_company_profile_repository.dart';
import 'visao_geral_mobile_shots_test.dart' as boot;

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();
  // O app não declara `fontFamily` no tema: no aparelho ele usa a fonte do
  // sistema (SF Pro no iPhone). No ambiente de teste a família resolvida é a
  // fonte de teste, que é MUITO mais larga — "Pacote Casamento Completo" mede
  // 406 pt nela e 226 pt na Inter. Sem corrigir isto, a captura e as medições
  // mentem: textos que cabem em uma linha no aparelho aparecem quebrados.
  // Registrando a Inter (mesma métrica da SF Pro) sob as famílias que o tema
  // resolve no teste, a evidência passa a refletir o aparelho.
  for (final family in const ['FlutterTest', 'Roboto', '.SF UI Text']) {
    final loader = FontLoader(family)
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await loader.load();
  }
  final serif = FontLoader('Playfair Display')
    ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
  await serif.load();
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
}

// ---------------------------------------------------------------- semeadura

final _today = DateTime.now();

Client _client({
  required String id,
  required String name,
  required ClientType type,
  String? tradeName,
  String? city,
  String? state,
  DateTime? birthday,
  int daysAgo = 0,
}) {
  return Client(
    id: id,
    createdAt: _today.subtract(Duration(days: daysAgo)),
    type: type,
    name: name,
    tradeName: tradeName,
    phone: '(11) 98765-4321',
    whatsApp: '11987654321',
    email: 'contato@exemplo.com.br',
    document: type == ClientType.individual
        ? '123.456.789-00'
        : '12.345.678/0001-90',
    birthday: birthday,
    address: city == null
        ? null
        : ClientAddress(
            street: 'Rua das Acácias',
            number: '120',
            neighborhood: 'Jardim Europa',
            city: city,
            state: state ?? 'SP',
            postalCode: '01455-000',
          ),
  );
}

List<Client> _clients() => [
  // Casos reais do iPhone: nome longo, nome fantasia longo, PF e PJ.
  _client(
    id: 'c1',
    name: 'Mariana Albuquerque de Vasconcelos',
    type: ClientType.individual,
    city: 'São Paulo',
    state: 'SP',
    birthday: DateTime(1979, _today.month, 12),
    daysAgo: 0,
  ),
  _client(
    id: 'c2',
    name: 'Rafael Nogueira',
    type: ClientType.individual,
    city: 'Campinas',
    state: 'SP',
    birthday: DateTime(1985, _today.month, 28),
    daysAgo: 1,
  ),
  _client(
    id: 'c3',
    name: 'Buffet Estrela do Sul Eventos e Cerimônias Ltda',
    tradeName: 'Buffet Estrela do Sul',
    type: ClientType.company,
    city: 'Belo Horizonte',
    state: 'MG',
    daysAgo: 2,
  ),
  _client(
    id: 'c4',
    name: 'Construtora Vale Verde Empreendimentos Imobiliários',
    tradeName: 'Vale Verde',
    type: ClientType.company,
    city: 'Curitiba',
    state: 'PR',
    daysAgo: 4,
  ),
  _client(
    id: 'c5',
    name: 'Ana Paula Ferraz',
    type: ClientType.individual,
    city: 'Santos',
    state: 'SP',
    birthday: DateTime(1990, _today.month, 3),
    daysAgo: 6,
  ),
  _client(
    id: 'c6',
    name: 'Instituto Cultural Aurora Boreal',
    tradeName: 'Aurora Boreal',
    type: ClientType.company,
    city: 'Rio de Janeiro',
    state: 'RJ',
    daysAgo: 9,
  ),
];

/// Compromissos do dia com horas distintas — a manhã/tarde da régua precisa de
/// conteúdo real para a captura provar o cartão padrão (não o grupo de
/// simultâneos, que é um caso próprio).
List<AgendaBlock> _agendaBlocks() {
  final day = _today;
  AgendaBlock block(String id, String title, int from, int to, int minutesEnd) {
    return AgendaBlock(
      id: id,
      title: title,
      start: DateTime(day.year, day.month, day.day, from),
      end: DateTime(day.year, day.month, day.day, to, minutesEnd),
      createdAt: day,
      updatedAt: day,
      scope: AgendaOccupancyScope.commercial,
      kind: AgendaBlockKind.event,
    );
  }

  return [
    block('b1', 'Montagem de palco e som', 9, 11, 0),
    block('b2', 'Reunião com Buffet Estrela do Sul', 13, 14, 30),
    block('b3', 'Passagem de som', 15, 16, 30),
    block('b4', 'Degustação de menu', 18, 19, 0),
  ];
}

/// Contratos gerados a partir dos orçamentos semeados, em estados diferentes:
/// é o que a lista precisa mostrar (número, estado, cliente, evento, origem).
List<Contract> _contracts() {
  return [
    buildTestContract(
      id: 'ctr-1',
      quoteId: 'q1',
      contractNumber: 'CTR-2026-0001',
      status: ContractStatus.sent,
      generatedAt: DateTime(2026, 10, 10),
      sentAt: DateTime(2026, 10, 11),
    ),
    buildTestContract(
      id: 'ctr-2',
      quoteId: 'q2',
      contractNumber: 'CTR-2026-0002',
      status: ContractStatus.signed,
      generatedAt: DateTime(2026, 9, 28),
      sentAt: DateTime(2026, 9, 29),
      signedAt: DateTime(2026, 10, 2),
    ),
  ];
}

List<CatalogItem> _catalogItems() => [
  CatalogItem(
    id: 'p1',
    createdAt: _today,
    type: CatalogItemType.package,
    name: 'Pacote Casamento Completo',
    category: CatalogCategory.team,
    unit: 'pacote',
    price: 1850000,
    active: true,
    description: 'Cerimonial, buffet e decoração para até 150 convidados.',
    components: [
      CatalogPackageComponent(
        catalogItemId: 's1',
        nameSnapshot: 'Cerimonial e Coordenação de Dia',
        unitSnapshot: 'diária',
        typeSnapshot: 'service',
        categorySnapshot: 'team',
        quantityPerPackage: 1,
      ),
      CatalogPackageComponent(
        catalogItemId: 'e1',
        nameSnapshot: 'Mesa de Som Digital 16 Canais',
        unitSnapshot: 'unidade',
        typeSnapshot: 'equipment',
        categorySnapshot: 'sound',
        quantityPerPackage: 2,
      ),
    ],
  ),
  CatalogItem(
    id: 'p2',
    createdAt: _today,
    type: CatalogItemType.package,
    name: 'Pacote Corporativo Executivo',
    category: CatalogCategory.structure,
    unit: 'pacote',
    price: 920000,
    active: true,
    description: 'Estrutura, som e coffee break para eventos de um dia.',
  ),
  CatalogItem(
    id: 's1',
    createdAt: _today,
    type: CatalogItemType.service,
    name: 'Cerimonial e Coordenação de Dia',
    category: CatalogCategory.team,
    unit: 'diária',
    price: 380000,
    active: true,
  ),
  CatalogItem(
    id: 'e1',
    createdAt: _today,
    type: CatalogItemType.equipment,
    name: 'Mesa de Som Digital 16 Canais',
    category: CatalogCategory.sound,
    unit: 'unidade',
    price: 145000,
    active: true,
  ),
];

List<FinancialEntry> _entries() {
  final day = DateTime(_today.year, _today.month, 12);
  return [
    FinancialEntry(
      id: 'f1',
      kind: FinancialFlowKind.income,
      description: 'Sinal do casamento Mariana e Rafael',
      amountCents: 640000,
      date: day,
      categoryId: 'cat-income',
      status: FinancialEntryStatus.paid,
      paidAt: day,
      createdAt: day,
      updatedAt: day,
    ),
    FinancialEntry(
      id: 'f2',
      kind: FinancialFlowKind.expense,
      description: 'Locação de gerador e iluminação cênica',
      amountCents: 218000,
      date: day,
      categoryId: 'cat-expense',
      status: FinancialEntryStatus.paid,
      paidAt: day,
      createdAt: day,
      updatedAt: day,
    ),
    FinancialEntry(
      id: 'f3',
      kind: FinancialFlowKind.income,
      description: 'Evento corporativo — 2ª parcela',
      amountCents: 480000,
      date: DateTime(_today.year, _today.month, 20),
      categoryId: 'cat-income',
      status: FinancialEntryStatus.pending,
      createdAt: day,
      updatedAt: day,
    ),
  ];
}

List<FinancialCategory> _categories() => [
  FinancialCategory(
    id: 'cat-income',
    name: 'Receitas de eventos',
    kind: FinancialFlowKind.income,
    createdAt: _today,
  ),
  FinancialCategory(
    id: 'cat-expense',
    name: 'Produção e fornecedores',
    kind: FinancialFlowKind.expense,
    createdAt: _today,
  ),
];

Quote _quote({
  required String id,
  required String number,
  required String clientName,
  required String eventName,
  required QuoteStatus status,
  required int totalCents,
}) {
  return Quote(
    id: id,
    number: number,
    status: status,
    clientSnapshot: QuoteClientSnapshot(
      sourceClientId: 'client-$id',
      type: QuoteClientType.individual,
      displayName: clientName,
      phone: '11999990000',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: eventName,
      date: _today,
      startTime: '20:00',
      endTime: '23:30',
      venueName: 'Espaço Villa Jardim',
      addressSummary: 'Av. Paulista, 1200',
    ),
    items: const [],
    subtotalCents: totalCents,
    discountCents: 0,
    freightCents: 0,
    totalCents: totalCents,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: status,
        changedAt: _today,
      ),
    ],
    createdAt: _today,
    updatedAt: _today,
  );
}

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

Widget _app({bool seed = true}) {
  final profile = CompanyProfile(
    tradeName: 'Marcelo PP Festas & Eventos',
    createdAt: _today,
    updatedAt: _today,
  );

  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) {
        final database = AppDatabase.open(executor: NativeDatabase.memory());
        ref.onDispose(database.close);
        return database;
      }),
      ...clientRepositoryOverrides(
        repository: FakeClientRepository(
          initialClients: seed ? _clients() : const [],
        ),
      ),
      ...companyProfileRepositoryOverrides(
        repository: FakeCompanyProfileRepository(initialProfile: profile),
      ),
      ...catalogRepositoryOverrides(
        repository: FakeCatalogRepository(
          initialItems: seed ? _catalogItems() : const [],
        ),
      ),
      ...contractBootstrapOverrides(
        contractRepository: FakeContractRepository(
          initialContracts: seed ? _contracts() : const [],
        ),
      ),
      ...quoteRepositoryOverrides(
        repository: FakeQuoteRepository(
          initialQuotes: seed
              ? [
                  _quote(
                    id: 'q1',
                    number: 'ORC-2026-0001',
                    clientName: 'Mariana Albuquerque de Vasconcelos',
                    eventName: 'Casamento Mariana e Rafael',
                    status: QuoteStatus.approved,
                    totalCents: 3840000,
                  ),
                  _quote(
                    id: 'q2',
                    number: 'ORC-2026-0002',
                    clientName: 'Construtora Vale Verde',
                    eventName: 'Confraternização de fim de ano',
                    status: QuoteStatus.sent,
                    totalCents: 1290000,
                  ),
                  _quote(
                    id: 'q3',
                    number: 'ORC-2026-0003',
                    clientName: 'Ana Paula Ferraz',
                    eventName: 'Aniversário de 15 anos',
                    status: QuoteStatus.draft,
                    totalCents: 760000,
                  ),
                ]
              : const [],
        ),
      ),
      ...agendaBlockRepositoryOverrides(
        repository: FakeAgendaBlockRepository(
          initialBlocks: seed ? _agendaBlocks() : const [],
        ),
      ),
      ...financialRepositoryOverrides(
        entryRepository: FakeFinancialEntryRepository(
          initialEntries: seed ? _entries() : const [],
        ),
        categoryRepository: FakeFinancialCategoryRepository(
          initialCategories: seed ? _categories() : const [],
        ),
      ),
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

// ------------------------------------------------------------------ medições

/// Relata toda tinta cortada (reticências) ou fora da tela.
int _reportCuts(WidgetTester tester, String label) {
  var cut = 0;
  for (final element in find.byType(RichText).evaluate()) {
    final render = element.renderObject;
    if (render is! RenderParagraph) continue;
    final text = render.text.toPlainText();
    if (text.isEmpty || text.runes.length <= 1) continue;
    final rect = tester.getRect(find.byWidget(element.widget));
    if (rect.width <= 1) continue;
    final clipped = render.didExceedMaxLines;
    final overflowX = rect.right > 430.5 || rect.left < -0.5;
    if (clipped || overflowX) {
      cut++;
      debugPrint(
        'CORTE[$label] "$text" x=${rect.left.toStringAsFixed(0)}..'
        '${rect.right.toStringAsFixed(0)} '
        'reticencias=$clipped foraDaTela=$overflowX',
      );
    }
  }
  debugPrint('CORTES[$label] = $cut');
  return cut;
}

/// Relata textos que quebram em mais de uma linha.
int _reportWraps(WidgetTester tester, String label) {
  var wrapped = 0;
  for (final element in find.byType(RichText).evaluate()) {
    final render = element.renderObject;
    if (render is! RenderParagraph) continue;
    final text = render.text.toPlainText().trim();
    if (text.isEmpty || text.runes.length <= 2) continue;
    final rect = tester.getRect(find.byWidget(element.widget));
    if (rect.width <= 1) continue;
    // Compara com a altura de UMA linha da própria fonte: assim o título de 32
    // não é confundido com quebra, e o texto de apoio de 11 não passa.
    final fontSize = render.text.style?.fontSize ?? 14;
    final oneLine = fontSize * 1.75;
    if (rect.height > oneLine) {
      wrapped++;
      debugPrint(
        'QUEBRA[$label] "$text" altura=${rect.height.toStringAsFixed(0)} '
        'fonte=${fontSize.toStringAsFixed(0)} '
        'largura=${rect.width.toStringAsFixed(0)}',
      );
    }
  }
  debugPrint('QUEBRAS[$label] = $wrapped');
  return wrapped;
}

void _reportGeometry(WidgetTester tester, String label, List<String> keys) {
  for (final key in keys) {
    final finder = find.byKey(Key(key));
    if (finder.evaluate().isEmpty) {
      debugPrint('GEO[$label] $key = ausente');
      continue;
    }
    final r = tester.getRect(finder.first);
    debugPrint(
      'GEO[$label] $key x=${r.left.toStringAsFixed(1)}..'
      '${r.right.toStringAsFixed(1)} y=${r.top.toStringAsFixed(1)}..'
      '${r.bottom.toStringAsFixed(1)} (${r.width.toStringAsFixed(1)} x '
      '${r.height.toStringAsFixed(1)})',
    );
  }
}

Future<void> _open(WidgetTester tester, String route) async {
  AppRouter.router.go(route);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_secundarias/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  const size = Size(430, 932);

  Future<void> bootApp(WidgetTester tester, {bool seed = true}) async {
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.reset);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(_app(seed: seed));
    await tester.pumpAndSettle();
    // A marca real precisa estar decodificada antes do clique no login; sem
    // isto o golden registra o placeholder em vez do lockup.
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      for (final asset in const [
        'assets/branding/opper_pro/opper_pro_wordmark.png',
        'assets/branding/opper_pro/opper_pro_lockup.png',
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

  Future<void> audit(
    WidgetTester tester,
    String label,
    String shot,
    List<String> keys, {
    String? scrollKey,
  }) async {
    // A barra inferior do shell aparece quando o provider de atalhos resolve;
    // sem assentar os frames a captura pega a tela ainda sem ela.
    await tester.pumpAndSettle();
    // Capturar ANTES de falhar: a imagem é a evidência que o PO revisa.
    await _shot(tester, shot);
    _reportGeometry(tester, label, keys);
    _reportWraps(tester, label);
    _reportCuts(tester, label);

    // Segundo quadro, com a lista rolada: é onde aparecem os cortes que o topo
    // esconde (aniversariantes, últimas linhas, rodapé contra a barra).
    if (scrollKey != null) {
      final scroll = find.byKey(Key(scrollKey));
      if (scroll.evaluate().isNotEmpty) {
        await tester.drag(scroll.first, const Offset(0, -640));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await _shot(tester, '${shot}_rolado');
        _reportCuts(tester, '${label}_rolado');
      }
    }
  }

  const bottomBar = 'app_shell_bottom_bar';

  testWidgets('Clientes 430x932', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.clients);
    await audit(tester, 'clientes', '01_clientes_430x932', const [
      bottomBar,
      'client_back_button',
      'clients_scroll',
    ], scrollKey: 'clients_scroll');
  });

  testWidgets('Catálogo 430x932', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.catalog);
    await audit(tester, 'catalogo', '02_catalogo_430x932', const [
      bottomBar,
      'catalog_back_button',
      'catalog_scroll',
    ], scrollKey: 'catalog_scroll');
  });

  testWidgets('Orçamentos 430x932', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.quotes);
    await audit(tester, 'orcamentos', '03_orcamentos_430x932', const [
      bottomBar,
      'quotes_list',
    ], scrollKey: 'quotes_list');
  });

  testWidgets('Contratos 430x932', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.contracts);
    await audit(tester, 'contratos', '04_contratos_430x932', const [
      bottomBar,
      'contracts_back_button',
    ], scrollKey: 'contracts_scroll');
  });

  testWidgets('Agenda 430x932', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.agenda);
    await audit(tester, 'agenda', '05_agenda_430x932', const [bottomBar],
        scrollKey: 'agenda_mobile_scroll');
  });

  testWidgets('Financeiro 430x932', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.financial);
    await audit(tester, 'financeiro', '06_financeiro_430x932', const [
      bottomBar,
    ], scrollKey: 'financial_scroll');
  });

  testWidgets('PROBE — fontes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Column(
            children: [
              Text('Pacote Casamento Completo',
                  key: Key('default'), style: TextStyle(fontSize: 16)),
              Text('Pacote Casamento Completo',
                  key: Key('inter'),
                  style: TextStyle(fontSize: 16, fontFamily: 'Inter')),
              Text('Pacote Casamento Completo',
                  key: Key('roboto'),
                  style: TextStyle(fontSize: 16, fontFamily: 'Roboto')),
            ],
          ),
        ),
      ),
    );
    for (final key in ['default', 'inter', 'roboto']) {
      final finder = find.byKey(Key(key));
      final r = tester.getRect(finder);
      final ro = tester.renderObject(finder);
      final boxes = ro is RenderParagraph
          ? ro.getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 1000),
            )
          : const <TextBox>[];
      debugPrint(
        'PROBEFONT $key width=${r.width.toStringAsFixed(0)} '
        'lines=${boxes.length} boxes=${[
          for (final b in boxes) '${b.left.toStringAsFixed(0)}-${b.right.toStringAsFixed(0)}',
        ]}',
      );
    }
  });

  testWidgets('PROBE — financeiro vazio', (tester) async {
    await bootApp(tester, seed: false);
    await _open(tester, AppRoutes.financial);
    for (final element in find.byType(Text).evaluate()) {
      final text = (element.widget as Text).data;
      if (text == null || text.isEmpty) continue;
      final r = tester.getRect(find.byWidget(element.widget));
      debugPrint(
        'PROBEFIN "$text" y=${r.top.toStringAsFixed(0)}..'
        '${r.bottom.toStringAsFixed(0)}',
      );
    }
  });

  testWidgets('PROBE — chips de status dos orçamentos', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.quotes);
    for (final key in const [
      'quotes_filter_all',
      'quotes_filter_draft',
      'quotes_filter_sent',
    ]) {
      final finder = find.byKey(Key(key));
      if (finder.evaluate().isEmpty) {
        debugPrint('PROBECHIP $key = ausente');
        continue;
      }
      final r = tester.getRect(finder.first);
      debugPrint(
        'PROBECHIP $key x=${r.left.toStringAsFixed(1)}..'
        '${r.right.toStringAsFixed(1)} y=${r.top.toStringAsFixed(1)}..'
        '${r.bottom.toStringAsFixed(1)}',
      );
    }
  });

  testWidgets('PROBE — caixas do catálogo', (tester) async {
    await bootApp(tester);
    await _open(tester, AppRoutes.catalog);
    for (final finder in [
      find.text('Pacote Casamento Completo'),
      find.text('Pacote Corporativo Executivo'),
      find.textContaining('itens'),
    ]) {
      if (finder.evaluate().isEmpty) {
        debugPrint('PROBE ausente');
        continue;
      }
      final r = tester.getRect(finder.first);
      final w = tester.widget(finder.first);
      final ro = tester.renderObject(finder.first);
      var lines = -1;
      var lineWidths = <String>[];
      if (ro is RenderParagraph) {
        final boxes = ro.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 1000),
        );
        lines = boxes.length;
        lineWidths = [
          for (final b in boxes) '${b.left.toStringAsFixed(0)}-${b.right.toStringAsFixed(0)}',
        ];
      }
      debugPrint(
        'PROBE "${(w as Text).data}" '
        'x=${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
        'y=${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
        'size=${(w.style?.fontSize)} maxLines=${w.maxLines} '
        'family=${w.style?.fontFamily} lines=$lines boxes=$lineWidths '
        'scaler=${MediaQuery.textScalerOf(tester.element(finder.first))}',
      );
    }
    debugPrint('PROBE textos: ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}');
  });

  testWidgets('Estados vazios 430x932', (tester) async {
    await bootApp(tester, seed: false);

    await _open(tester, AppRoutes.clients);
    await audit(tester, 'vazio_clientes', '07_vazio_clientes_430x932', const [
      bottomBar,
    ]);

    await _open(tester, AppRoutes.catalog);
    await audit(tester, 'vazio_catalogo', '08_vazio_catalogo_430x932', const [
      bottomBar,
    ]);

    await _open(tester, AppRoutes.quotes);
    await audit(tester, 'vazio_orcamentos', '09_vazio_orcamentos_430x932', const [
      bottomBar,
    ]);

    await _open(tester, AppRoutes.contracts);
    await audit(tester, 'vazio_contratos', '10_vazio_contratos_430x932', const [
      bottomBar,
    ]);

    await _open(tester, AppRoutes.financial);
    await audit(tester, 'vazio_financeiro', '11_vazio_financeiro_430x932', const [
      bottomBar,
    ]);
  });
}
