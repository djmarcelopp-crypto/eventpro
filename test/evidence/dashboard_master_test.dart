import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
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
    eventSnapshot: QuoteEventSnapshot(
      name: 'Casamento Ana & João',
      type: 'Casamento',
      date: DateTime(2026, 10, 30),
    ),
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
    eventSnapshot: QuoteEventSnapshot(
      name: 'Convenção Anual Alfa Group',
      type: 'Corporativo',
      date: DateTime(2026, 11, 7),
    ),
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
    eventSnapshot: QuoteEventSnapshot(
      name: 'Leilão do Amor — Zebu Leilões',
      type: 'Leilão',
      date: DateTime(2026, 11, 21),
    ),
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
    issueDate: DateTime(2026, 10, 3),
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
    issueDate: DateTime(2026, 10, 14),
  ),
  // Série de demonstração: um faturamento por mês para que o painel
  // "Faturamento Mensal" mostre a composição completa da referência
  // (12 barras). São dados de harness — nada é gravado no banco.
  for (var month = 1; month <= 12; month++)
    Invoice(
      id: 'inv-ser-$month',
      quoteId: 'q1',
      invoiceNumber: 'NF-2026-10${month.toString().padLeft(2, '0')}',
      type: InvoiceType.service,
      status: InvoiceStatus.paid,
      subtotalCents: 240000 + month * 96000,
      taxCents: 0,
      discountCents: 0,
      totalCents: 240000 + month * 96000,
      createdAt: _seedCreated,
      updatedAt: _seedCreated,
      issueDate: DateTime(2026, month, 8),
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
        // Agenda: sem o port de clima a chamada Open-Meteo/path_provider fica
        // pendente e o `pumpAndSettle` nunca assenta. O cartão mostra o estado
        // de carregamento — artefato de harness, declarado no relatório.
        agendaWeatherPortProvider.overrideWithValue(null),
        // Banco EM MEMÓRIA: o DJ PRO AI resolve o banco real via path_provider,
        // que não existe no ambiente de teste. Nenhum arquivo é aberto.
        appDatabaseProvider.overrideWith((ref) {
          final database = AppDatabase.open(
            executor: NativeDatabase.memory(),
          );
          ref.onDispose(database.close);
          return database;
        }),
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 900));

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
    matchesGoldenFile('shots/$name'),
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
    final serif = FontLoader('Playfair Display')
      ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await serif.load();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
    await roboto.load();
  });

  testWidgets('master 1585x992 — dashboard 1:1', (tester) async {
    await _openApp(tester, const Size(1585, 992), AppRoutes.dashboard);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(EventProApp)),
    );
    final ql = container.read(quotesProvider);
    debugPrint('PROBE quotes=${ql.length}');
    if (ql.isNotEmpty) {
      debugPrint('PROBE statuses=${ql.map((q) => '${q.status}:${q.eventSnapshot.date}').join('|')}');
    }
    for (final label in ['Bem-vindo de volta', 'Faturamento do mês', 'Próximos eventos']) {
      final f = find.textContaining(label);
      if (f.evaluate().isEmpty) {
        debugPrint('PROBE "$label" ABSENT');
      } else {
        final r = tester.getRect(f.first);
        debugPrint('PROBE "$label" y${r.top.toStringAsFixed(1)} h${r.height.toStringAsFixed(1)}');
      }
    }
    await _shot(tester, '60_master_1585x992_dashboard.png');
  });
}
