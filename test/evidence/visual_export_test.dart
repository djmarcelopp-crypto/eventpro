import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/billing/models/invoice.dart';
import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/models/invoice_type.dart';
import 'package:eventpro/features/billing/providers/invoice_item_repository_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_repository_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_service_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_workflow_service_provider.dart';
import 'package:eventpro/features/billing/utils/invoice_workflow_service.dart';
import 'package:eventpro/features/catalog/catalog_category.dart';
import 'package:eventpro/features/catalog/catalog_item_type.dart';
import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/catalog/providers/catalog_repository_provider.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/models/client_address.dart';
import 'package:eventpro/features/clients/providers/client_repository_provider.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/providers/contract_clause_library_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_clause_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_event_snapshot_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_template_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_write_transaction_provider.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/providers/equipment_category_repository_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_repository_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_repository_provider.dart';
import 'package:eventpro/features/financial/models/financial_category.dart';
import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/providers/financial_category_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_entry_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_receipt_repository_provider.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/logistics/providers/quote_vehicle_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/vehicle_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/vehicle_type_repository_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/providers/company_profile_provider.dart';
import 'package:eventpro/features/settings/providers/company_profile_repository_provider.dart';
import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:eventpro/features/team/providers/quote_team_repository_provider.dart';
import 'package:eventpro/features/team/providers/team_member_repository_provider.dart';
import 'package:eventpro/features/team/providers/team_role_repository_provider.dart';
import 'package:eventpro/main.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/agenda/agenda_test_helpers.dart';
import '../features/agenda/fakes/fake_agenda_block_repository.dart';
import '../features/billing/fakes/fake_invoice_item_repository.dart';
import '../features/billing/fakes/fake_invoice_repository.dart';
import '../features/catalog/fakes/fake_catalog_repository.dart';
import '../features/clients/fakes/fake_client_repository.dart';
import '../features/contracts/fakes/fake_contract_clause_library_repository.dart';
import '../features/contracts/fakes/fake_contract_clause_repository.dart';
import '../features/contracts/fakes/fake_contract_event_snapshot_repository.dart';
import '../features/contracts/fakes/fake_contract_repository.dart';
import '../features/contracts/fakes/fake_contract_template_repository.dart';
import '../features/equipment/fakes/fake_equipment_category_repository.dart';
import '../features/equipment/fakes/fake_equipment_repository.dart';
import '../features/equipment/fakes/fake_quote_equipment_repository.dart';
import '../features/financial/fakes/fake_financial_category_repository.dart';
import '../features/financial/fakes/fake_financial_entry_repository.dart';
import '../features/financial/fakes/fake_financial_receipt_repository.dart';
import '../features/logistics/fakes/fake_quote_vehicle_repository.dart';
import '../features/logistics/fakes/fake_vehicle_repository.dart';
import '../features/logistics/fakes/fake_vehicle_type_repository.dart';
import '../features/quotes/fakes/fake_quote_repository.dart';
import '../features/settings/fakes/fake_company_profile_repository.dart';
import '../features/team/fakes/fake_quote_team_repository.dart';
import '../features/team/fakes/fake_team_member_repository.dart';
import '../features/team/fakes/fake_team_role_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// EXPORT DE EVIDÊNCIA VISUAL (não é gate de regressão)
//
//   flutter test test/evidence/visual_evidence_export_test.dart --update-goldens
//
// Monta o app REAL (EventProApp + shell + router de produção) com repositórios
// em memória semeados, navega por rota e captura a tela por módulo/dispositivo.
// Nenhum banco Drift é aberto; nenhum dado de produção é lido.
// ─────────────────────────────────────────────────────────────────────────────

final _seedCreated = DateTime(2026, 1, 1);

// ── FIXTURES ─────────────────────────────────────────────────────────────────

List<Client> _clients() => [
  Client(
    id: 'c1',
    createdAt: _seedCreated,
    type: ClientType.company,
    name: 'Alfa Group Eventos',
    tradeName: 'Alfa Group',
    phone: '67999991111',
    whatsApp: '67999991111',
    email: 'contato@alfagroup.com.br',
    document: '11222333000181',
    address: const ClientAddress(
      street: 'Av. Afonso Pena',
      number: '1200',
      city: 'Campo Grande',
      state: 'MS',
    ),
  ),
  Client(
    id: 'c2',
    createdAt: _seedCreated,
    type: ClientType.individual,
    name: 'Ana Beatriz Souza',
    phone: '67999992222',
    whatsApp: '67999992222',
    email: 'ana.souza@example.com',
    document: '52998224725',
  ),
  Client(
    id: 'c3',
    createdAt: _seedCreated,
    type: ClientType.company,
    name: 'Zebu Leilões',
    tradeName: 'Zebu Leilões',
    phone: '67999993333',
    whatsApp: '67999993333',
    email: 'eventos@zebu.com.br',
    document: '22333444000199',
  ),
  Client(
    id: 'c4',
    createdAt: _seedCreated,
    type: ClientType.individual,
    name: 'Igreja Matriz São João',
    phone: '67999994444',
    email: 'matriz@example.com',
  ),
];

List<CatalogItem> _catalog() => [
  CatalogItem.fromForm(
    type: CatalogItemType.equipment,
    name: 'PAR LED 18x15',
    category: CatalogCategory.lighting,
    unit: 'Unidade',
    price: 250,
    id: 'cat1',
    createdAt: _seedCreated,
  ),
  CatalogItem.fromForm(
    type: CatalogItemType.equipment,
    name: 'PAINEL DE LED P3.9 2x3',
    category: CatalogCategory.ledPanel,
    unit: 'Unidade',
    price: 1900,
    id: 'cat2',
    createdAt: _seedCreated,
  ),
  CatalogItem.fromForm(
    type: CatalogItemType.equipment,
    name: 'CAIXA DE SOM ATIVA 15"',
    category: CatalogCategory.sound,
    unit: 'Unidade',
    price: 450,
    id: 'cat3',
    createdAt: _seedCreated,
  ),
  CatalogItem.fromForm(
    type: CatalogItemType.service,
    name: 'DJ PROFISSIONAL',
    category: CatalogCategory.dj,
    unit: 'Diária',
    price: 1200,
    id: 'cat4',
    createdAt: _seedCreated,
  ),
  CatalogItem.fromForm(
    type: CatalogItemType.package,
    name: 'KIT PISTA COMPLETO',
    category: CatalogCategory.structure,
    unit: 'Pacote',
    price: 5800,
    id: 'cat5',
    createdAt: _seedCreated,
  ),
];

List<Quote> _quotes() => [
  Quote(
    id: 'q1',
    number: 'ORC-2026-0001',
    status: QuoteStatus.sent,
    clientSnapshot: QuoteClientSnapshot.fromClient(_clients().first),
    eventSnapshot: QuoteEventSnapshot.empty,
    items: const [],
    subtotalCents: 900000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 900000,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.draft,
        changedAt: _seedCreated,
      ),
    ],
    createdAt: DateTime(2026, 10, 2),
    updatedAt: DateTime(2026, 10, 2),
  ),
  Quote(
    id: 'q2',
    number: 'ORC-2026-0002',
    status: QuoteStatus.approved,
    clientSnapshot: QuoteClientSnapshot.fromClient(_clients()[1]),
    eventSnapshot: QuoteEventSnapshot.empty,
    items: const [],
    subtotalCents: 485000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 485000,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.draft,
        changedAt: _seedCreated,
      ),
    ],
    createdAt: DateTime(2026, 10, 14),
    updatedAt: DateTime(2026, 10, 14),
  ),
  Quote(
    id: 'q3',
    number: 'ORC-2026-0003',
    status: QuoteStatus.draft,
    clientSnapshot: QuoteClientSnapshot.fromClient(_clients()[2]),
    eventSnapshot: QuoteEventSnapshot.empty,
    items: const [],
    subtotalCents: 1250000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 1250000,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.draft,
        changedAt: _seedCreated,
      ),
    ],
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<AgendaBlock> _blocks() => [
  for (var i = 0; i < 6; i++)
    AgendaBlock(
      id: 'b$i',
      title: const [
        'CASAMENTO ANA & JOÃO',
        'INAUGURAÇÃO IGREJA MATRIZ',
        'LEILÃO DO AMOR - ZEBU LEILÕES',
        'CONVENÇÃO ANUAL ALFA GROUP',
        'LANÇAMENTO COLEÇÃO INVERNO 2026',
        'JANTAR DE CONFRATERNIZAÇÃO',
      ][i],
      start: DateTime(2026, 10, 21 + i, 18),
      end: DateTime(2026, 10, 21 + i, 23),
      createdAt: _seedCreated,
      updatedAt: _seedCreated,
    ),
];

List<EquipmentCategory> _equipmentCategories() => [
  EquipmentCategory(
    id: 'ec1',
    name: 'Iluminação',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  EquipmentCategory(
    id: 'ec2',
    name: 'Som',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  EquipmentCategory(
    id: 'ec3',
    name: 'Vídeo',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<Equipment> _equipment() => [
  Equipment(
    id: 'e1',
    name: 'PAR LED 18x15',
    categoryId: 'ec1',
    totalQuantity: 40,
    status: EquipmentStatus.available,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Equipment(
    id: 'e2',
    name: 'PAINEL DE LED P3.9 2x3',
    categoryId: 'ec3',
    totalQuantity: 4,
    status: EquipmentStatus.reserved,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Equipment(
    id: 'e3',
    name: 'CAIXA DE SOM ATIVA 15"',
    categoryId: 'ec2',
    totalQuantity: 12,
    status: EquipmentStatus.available,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Equipment(
    id: 'e4',
    name: 'MOVING HEAD BEAM 230W',
    categoryId: 'ec1',
    totalQuantity: 8,
    status: EquipmentStatus.maintenance,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<FinancialCategory> _financialCategories() => [
  FinancialCategory(
    id: 'fc1',
    name: 'Locação de Espaço',
    kind: FinancialFlowKind.expense,
    createdAt: _seedCreated,
  ),
  FinancialCategory(
    id: 'fc2',
    name: 'Eventos',
    kind: FinancialFlowKind.income,
    createdAt: _seedCreated,
  ),
  FinancialCategory(
    id: 'fc3',
    name: 'Equipe',
    kind: FinancialFlowKind.expense,
    createdAt: _seedCreated,
  ),
];

List<FinancialEntry> _entries() => [
  FinancialEntry(
    id: 'f1',
    kind: FinancialFlowKind.income,
    description: 'Sinal Casamento Ana & João',
    amountCents: 450000,
    date: DateTime(2026, 10, 5),
    categoryId: 'fc2',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  FinancialEntry(
    id: 'f2',
    kind: FinancialFlowKind.income,
    description: 'Locação Leilão Zebu',
    amountCents: 1250000,
    date: DateTime(2026, 10, 12),
    categoryId: 'fc2',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  FinancialEntry(
    id: 'f3',
    kind: FinancialFlowKind.expense,
    description: 'Equipe de montagem',
    amountCents: 180000,
    date: DateTime(2026, 10, 14),
    categoryId: 'fc3',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  FinancialEntry(
    id: 'f4',
    kind: FinancialFlowKind.expense,
    description: 'Locação de gerador',
    amountCents: 95000,
    date: DateTime(2026, 10, 18),
    categoryId: 'fc1',
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<ContractClauseLibraryItem> _clauses() => [
  for (final (i, title) in const [
    'Objeto do Contrato',
    'Prazo de Execução',
    'Condições de Pagamento',
    'Cancelamento e Remarcação',
    'Responsabilidade por Danos',
    'Foro de Eleição',
  ].indexed)
    ContractClauseLibraryItem(
      id: 'cl-$i',
      title: title,
      summary: 'Cláusula padrão da biblioteca oficial.',
      content: 'Texto integral da cláusula "$title".',
      position: i,
      createdAt: _seedCreated,
      updatedAt: _seedCreated,
    ),
];

List<Contract> _contracts() => [
  Contract(
    id: 'ct1',
    quoteId: 'q1',
    contractNumber: 'CT-2026-0001',
    status: ContractStatus.signed,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Contract(
    id: 'ct2',
    quoteId: 'q2',
    contractNumber: 'CT-2026-0002',
    status: ContractStatus.sent,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Contract(
    id: 'ct3',
    quoteId: 'q3',
    contractNumber: 'CT-2026-0003',
    status: ContractStatus.draft,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<Invoice> _invoices() => [
  Invoice(
    id: 'inv1',
    quoteId: 'q1',
    invoiceNumber: 'NF-2026-0001',
    type: InvoiceType.service,
    status: InvoiceStatus.paid,
    subtotalCents: 900000,
    taxCents: 0,
    discountCents: 0,
    totalCents: 900000,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Invoice(
    id: 'inv2',
    quoteId: 'q2',
    invoiceNumber: 'NF-2026-0002',
    type: InvoiceType.mixed,
    status: InvoiceStatus.issued,
    subtotalCents: 485000,
    taxCents: 0,
    discountCents: 0,
    totalCents: 485000,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<TeamMember> _team() => [
  TeamMember(
    id: 'tm1',
    name: 'Carlos Andrade',
    phone: '67999990001',
    roleId: 'role1',
    dailyRate: 25000,
    status: TeamMemberStatus.active,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  TeamMember(
    id: 'tm2',
    name: 'Juliana Prado',
    phone: '67999990002',
    roleId: 'role1',
    dailyRate: 32000,
    status: TeamMemberStatus.active,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  TeamMember(
    id: 'tm3',
    name: 'Rafael Lima',
    phone: '67999990003',
    roleId: 'role2',
    dailyRate: 28000,
    status: TeamMemberStatus.unavailable,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

List<Vehicle> _vehicles() => [
  Vehicle(
    id: 'v1',
    plate: 'QPR-1A23',
    vehicleTypeId: 'vt1',
    payloadCapacityKg: 3500,
    volumeCapacityM3: 22,
    status: VehicleStatus.available,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
  Vehicle(
    id: 'v2',
    plate: 'QPR-4B56',
    vehicleTypeId: 'vt1',
    payloadCapacityKg: 1200,
    volumeCapacityM3: 9,
    status: VehicleStatus.maintenance,
    createdAt: _seedCreated,
    updatedAt: _seedCreated,
  ),
];

// ── HARNESS ──────────────────────────────────────────────────────────────────

List<Override> _overrides() {
  final quoteRepo = FakeQuoteRepository(initialQuotes: _quotes());
  return [
    quoteRepositoryProvider.overrideWithValue(quoteRepo),
    clientRepositoryProvider.overrideWithValue(
      FakeClientRepository(initialClients: _clients()),
    ),
    catalogRepositoryProvider.overrideWithValue(
      FakeCatalogRepository(initialItems: _catalog()),
    ),
    agendaBlockRepositoryProvider.overrideWithValue(
      FakeAgendaBlockRepository(initialBlocks: _blocks()),
    ),
    ..._contractOverrides(),
    ..._equipmentOverrides(),
    ..._financialOverrides(),
    ..._billingOverrides(),
    ..._teamOverrides(),
    ..._logisticsOverrides(),
  ];
}

List<Override> _contractOverrides() => [
  contractRepositoryProvider.overrideWithValue(
    FakeContractRepository(initialContracts: _contracts()),
  ),
  contractTemplateRepositoryProvider.overrideWithValue(
    FakeContractTemplateRepository(),
  ),
  contractClauseRepositoryProvider.overrideWithValue(
    FakeContractClauseRepository(),
  ),
  contractClauseLibraryRepositoryProvider.overrideWithValue(
    FakeContractClauseLibraryRepository(initialItems: _clauses()),
  ),
  contractEventSnapshotRepositoryProvider.overrideWithValue(
    FakeContractEventSnapshotRepository(),
  ),
  // A transação real abriria o banco Drift; aqui ela apenas executa a ação.
  contractWriteTransactionProvider.overrideWithValue(
    <T>(Future<T> Function() action) => action(),
  ),
];

List<Override> _equipmentOverrides() => [
  equipmentRepositoryProvider.overrideWithValue(
    FakeEquipmentRepository(initialEquipment: _equipment()),
  ),
  equipmentCategoryRepositoryProvider.overrideWithValue(
    FakeEquipmentCategoryRepository(initialCategories: _equipmentCategories()),
  ),
  quoteEquipmentRepositoryProvider.overrideWithValue(
    FakeQuoteEquipmentRepository(),
  ),
];

List<Override> _financialOverrides() => [
  financialEntryRepositoryProvider.overrideWithValue(
    FakeFinancialEntryRepository(initialEntries: _entries()),
  ),
  financialCategoryRepositoryProvider.overrideWithValue(
    FakeFinancialCategoryRepository(initialCategories: _financialCategories()),
  ),
  financialReceiptRepositoryProvider.overrideWithValue(
    FakeFinancialReceiptRepository(),
  ),
];

List<Override> _billingOverrides() => [
  invoiceRepositoryProvider.overrideWithValue(
    FakeInvoiceRepository(initialInvoices: _invoices()),
  ),
  invoiceItemRepositoryProvider.overrideWithValue(FakeInvoiceItemRepository()),
  invoiceWorkflowServiceProvider.overrideWith(
    (ref) => InvoiceWorkflowService(
      invoiceService: ref.watch(invoiceServiceProvider),
      invoiceRepository: ref.watch(invoiceRepositoryProvider),
    ),
  ),
];

List<Override> _teamOverrides() => [
  teamMemberRepositoryProvider.overrideWithValue(
    FakeTeamMemberRepository(initialMembers: _team()),
  ),
  teamRoleRepositoryProvider.overrideWithValue(FakeTeamRoleRepository()),
  quoteTeamRepositoryProvider.overrideWithValue(FakeQuoteTeamRepository()),
];

List<Override> _logisticsOverrides() => [
  vehicleRepositoryProvider.overrideWithValue(
    FakeVehicleRepository(initialVehicles: _vehicles()),
  ),
  vehicleTypeRepositoryProvider.overrideWithValue(FakeVehicleTypeRepository()),
  quoteVehicleRepositoryProvider.overrideWithValue(
    FakeQuoteVehicleRepository(),
  ),
];

/// Abre o app real na rota pedida, com dados semeados e sem tocar o Drift.
Future<void> _openApp(
  WidgetTester tester,
  Size size,
  String location, {
  List<Override> extraOverrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ..._overrides(),
        companyProfileRepositoryProvider.overrideWithValue(
          FakeCompanyProfileRepository(),
        ),
        ...extraOverrides,
      ],
      child: const EventProApp(),
    ),
  );
  await tester.pumpAndSettle();

  // `AppRouter.router` é um singleton: sem voltar ao splash, o teste seguinte
  // herdaria a rota do anterior e o botão "Entrar" não existiria.
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
  final enter = find.text('Entrar');
  if (enter.evaluate().isNotEmpty) {
    await tester.tap(enter.first);
    await tester.pumpAndSettle();
  }

  AppRouter.router.go(location);
  await tester.pumpAndSettle();

  final container = ProviderScope.containerOf(
    tester.element(find.byType(EventProApp)),
  );
  container.read(companyProfileProvider.notifier).hydrate(
    CompanyProfile(
      tradeName: 'MARCELO PP FESTAS & EVENTOS',
      createdAt: _seedCreated,
      updatedAt: _seedCreated,
    ),
  );
  container.read(quotesProvider.notifier).hydrate(_quotes());
  // Os painéis da Visão Geral leem estes AsyncNotifiers: sem aguardá-los, os
  // indicadores apareceriam zerados na captura.
  await container.read(agendaBlocksProvider.future);
  container.read(agendaBlocksProvider.notifier).hydrate(_blocks());
  await container.read(contractProvider.future);
  await container.read(invoiceProvider.future);
  await container.read(equipmentProvider.future);
  await tester.pumpAndSettle();
  tester.takeException();
}

Future<void> _openAgenda(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await pumpAgendaApp(
    tester,
    today: DateTime(2026, 10, 21, 9),
    blocks: _blocks(),
  );
  await tester.pumpAndSettle();
  tester.takeException();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('visual_after/$name'),
  );
  // ignore: avoid_print
  print('SHOT $name');
}

const _desktop = Size(1600, 1000);
const _tablet = Size(834, 1112);
const _phone = Size(430, 932);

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
    final vibes = FontLoader('Great Vibes')
      ..addFont(rootBundle.load('assets/fonts/GreatVibes-Regular.ttf'));
    await vibes.load();
  });

  testWidgets('VISÃO GERAL — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.dashboard);
    await _shot(tester, '01_visao_geral_1600x1000.png');
  });

  testWidgets('VISÃO GERAL — tablet', (tester) async {
    await _openApp(tester, _tablet, AppRoutes.dashboard);
    await _shot(tester, '02_visao_geral_834x1112.png');
  });

  testWidgets('VISÃO GERAL — iPhone', (tester) async {
    await _openApp(tester, _phone, AppRoutes.dashboard);
    await _shot(tester, '03_visao_geral_430x932.png');
  });

  // A AGENDA é full-bleed (sem o rail lateral), então o harness dedicado da
  // Agenda reproduz exatamente a tela de produção — inclusive o isolamento do
  // port de clima, que impediria o `pumpAndSettle` de terminar.
  testWidgets('AGENDA — dia/desktop', (tester) async {
    await _openAgenda(tester, _desktop);
    await _shot(tester, '10_agenda_dia_1600x1000.png');
  });

  testWidgets('AGENDA — semana/desktop', (tester) async {
    await _openAgenda(tester, _desktop);
    await tester.tap(find.byKey(const Key('agenda_view_week')));
    await tester.pumpAndSettle();
    await _shot(tester, '11_agenda_semana_1600x1000.png');
  });

  testWidgets('AGENDA — mês/desktop', (tester) async {
    await _openAgenda(tester, _desktop);
    await tester.tap(find.byKey(const Key('agenda_view_month')));
    await tester.pumpAndSettle();
    await _shot(tester, '12_agenda_mes_1600x1000.png');
  });

  testWidgets('AGENDA — lista/desktop', (tester) async {
    await _openAgenda(tester, _desktop);
    await tester.tap(find.byKey(const Key('agenda_view_list')));
    await tester.pumpAndSettle();
    await _shot(tester, '13_agenda_lista_1600x1000.png');
  });

  testWidgets('AGENDA — tablet', (tester) async {
    await _openAgenda(tester, _tablet);
    await _shot(tester, '14_agenda_dia_834x1112.png');
  });

  testWidgets('AGENDA — iPhone', (tester) async {
    await _openAgenda(tester, _phone);
    await _shot(tester, '15_agenda_dia_430x932.png');
  });

  testWidgets('CLIENTES — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.clients);
    await _shot(tester, '20_clientes_1600x1000.png');
  });

  testWidgets('CLIENTES — iPhone', (tester) async {
    await _openApp(tester, _phone, AppRoutes.clients);
    await _shot(tester, '21_clientes_430x932.png');
  });

  testWidgets('CATÁLOGO — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.catalog);
    await _shot(tester, '30_catalogo_1600x1000.png');
  });

  testWidgets('ORÇAMENTOS — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.quotes);
    await _shot(tester, '40_orcamentos_1600x1000.png');
  });

  testWidgets('CONTRATOS — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.contracts);
    await _shot(tester, '50_contratos_1600x1000.png');
  });

  testWidgets('BIBLIOTECA DE CLÁUSULAS — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.contractClauseLibrary);
    await _shot(tester, '52_clausulas_1600x1000.png');
  });

  testWidgets('RECIBOS — desktop', (tester) async {
    await _openApp(tester, _desktop, '${AppRoutes.financial}/receipts');
    await _shot(tester, '55_recibos_1600x1000.png');
  });

  testWidgets('FINANCEIRO — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.financial);
    await _shot(tester, '60_financeiro_1600x1000.png');
  });

  testWidgets('FINANCEIRO — desktop (relatórios)', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.financial);
    // O painel de relatórios (evolução mensal + donut por categoria) fica
    // abaixo da dobra: rolado, ele é a evidência de que existe de fato.
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _shot(tester, '62_financeiro_relatorios_1600x1000.png');
  });

  testWidgets('ESTOQUE — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.equipment);
    await _shot(tester, '70_estoque_1600x1000.png');
  });

  testWidgets('EQUIPE — desktop', (tester) async {
    await _openApp(tester, _desktop, AppRoutes.team);
    await _shot(tester, '80_equipe_1600x1000.png');
  });

  testWidgets('CLIENTES — tablet', (tester) async {
    await _openApp(tester, _tablet, AppRoutes.clients);
    await _shot(tester, '22_clientes_834x1112.png');
  });

  testWidgets('FINANCEIRO — iPhone', (tester) async {
    await _openApp(tester, _phone, AppRoutes.financial);
    await _shot(tester, '61_financeiro_430x932.png');
  });

  testWidgets('ESTOQUE — tablet', (tester) async {
    await _openApp(tester, _tablet, AppRoutes.equipment);
    await _shot(tester, '71_estoque_834x1112.png');
  });

  testWidgets('ORÇAMENTOS — iPhone', (tester) async {
    await _openApp(tester, _phone, AppRoutes.quotes);
    await _shot(tester, '41_orcamentos_430x932.png');
  });

  testWidgets('DJ PRO AI — desktop', (tester) async {
    // O DJ PRO AI ainda toca o banco real em providers de conversa/feedback.
    // Aqui ele recebe um banco EM MEMÓRIA: nenhum arquivo de produção é aberto.
    await _openApp(
      tester,
      _desktop,
      AppRoutes.assistant,
      extraOverrides: [
        appDatabaseProvider.overrideWithValue(
          AppDatabase(NativeDatabase.memory()),
        ),
      ],
    );
    await _shot(tester, '90_djproai_1600x1000.png');
  });
}
