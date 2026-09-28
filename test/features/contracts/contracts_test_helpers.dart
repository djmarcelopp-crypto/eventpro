import 'package:eventpro/features/contracts/contract_clause_library_screen.dart';
import 'package:eventpro/features/contracts/contract_detail_screen.dart';
import 'package:eventpro/features/contracts/contract_editor_screen.dart';
import 'package:eventpro/features/contracts/contract_pdf_preview_screen.dart';
import 'package:eventpro/features/contracts/contract_template_detail_screen.dart';
import 'package:eventpro/features/contracts/contract_templates_screen.dart';
import 'package:eventpro/features/contracts/contracts_screen.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_template_provider.dart';
import 'package:eventpro/features/contracts/providers/quote_contract_provider.dart';
import 'package:eventpro/features/contracts/quote_contracts_screen.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../quotes/fakes/fake_quote_repository.dart';
import 'fakes/contracts_repository_test_overrides.dart';
import 'fakes/fake_contract_clause_library_repository.dart';
import 'fakes/fake_contract_clause_repository.dart';
import 'fakes/fake_contract_repository.dart';
import 'fakes/fake_contract_template_repository.dart';

Quote buildTestQuote({
  String id = 'quote-1',
  QuoteStatus status = QuoteStatus.approved,
}) {
  final now = DateTime(2026, 7, 13, 10);
  return Quote(
    id: id,
    number: 'ORC-001',
    status: status,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.individual,
      displayName: 'Maria Silva',
      phone: '67999998888',
    ),
    eventSnapshot: const QuoteEventSnapshot(
      name: 'Casamento',
      date: null,
      guestCount: 100,
    ),
    items: const [],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.draft,
        changedAt: now,
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );
}

ContractTemplate buildTestTemplate({
  String id = 'template-1',
  String name = 'Padrão',
  bool active = true,
  ContractTemplateCategory category = ContractTemplateCategory.geral,
  int sortOrder = 0,
  List<ContractTemplateClause> clauses = const [],
}) {
  final now = DateTime(2026, 1, 1);
  return ContractTemplate(
    id: id,
    name: name,
    description: 'Modelo padrão',
    active: active,
    category: category,
    sortOrder: sortOrder,
    clauses: clauses,
    createdAt: now,
    updatedAt: now,
  );
}

ContractClauseLibraryItem buildTestLibraryItem({
  String id = 'lib-1',
  String title = 'Objeto do contrato',
  String content = 'O presente instrumento tem por objeto...',
  int position = 1,
}) {
  final now = DateTime(2026, 1, 1);
  return ContractClauseLibraryItem(
    id: id,
    title: title,
    content: content,
    active: true,
    position: position,
    createdAt: now,
    updatedAt: now,
  );
}

ContractTemplateClause buildTestTemplateClause({
  required String templateId,
  required String libraryClauseId,
  int position = 1,
  bool isMandatory = true,
}) {
  final now = DateTime(2026, 1, 1);
  return ContractTemplateClause(
    templateId: templateId,
    libraryClauseId: libraryClauseId,
    position: position,
    isMandatory: isMandatory,
    createdAt: now,
    updatedAt: now,
  );
}

Contract buildTestContract({
  String id = 'contract-1',
  String quoteId = 'quote-1',
  String contractNumber = 'CTR-2026-0001',
  ContractStatus status = ContractStatus.draft,
  String? templateId,
  String? filePath,
  String notes = '',
  DateTime? generatedAt,
  DateTime? sentAt,
  DateTime? signedAt,
  DateTime? expiresAt,
}) {
  final now = DateTime(2026, 1, 1, 12);
  return Contract(
    id: id,
    quoteId: quoteId,
    templateId: templateId,
    contractNumber: contractNumber,
    status: status,
    filePath: filePath,
    notes: notes,
    generatedAt: generatedAt,
    sentAt: sentAt,
    signedAt: signedAt,
    expiresAt: expiresAt,
    createdAt: now,
    updatedAt: now,
  );
}

Future<ProviderContainer> pumpContractsApp(
  WidgetTester tester, {
  List<Contract> contracts = const [],
  List<ContractTemplate>? templates,
  List<Quote> quotes = const [],
  List<ContractClause> clauses = const [],
  List<ContractClauseLibraryItem> libraryItems = const [],
  String initialLocation = '/contracts',
  List<Override> extraOverrides = const [],
  FakeContractRepository? contractRepository,
  FakeContractTemplateRepository? templateRepository,
  FakeQuoteRepository? quoteRepository,
  FakeContractClauseRepository? clauseRepository,
  FakeContractClauseLibraryRepository? clauseLibraryRepository,
  DateTime Function()? clock,
  bool hydrateQuotes = true,
}) async {
  final resolvedTemplates = templates ?? [buildTestTemplate()];
  final contractRepo =
      contractRepository ?? FakeContractRepository(initialContracts: contracts);
  final templateRepo =
      templateRepository ??
      FakeContractTemplateRepository(initialTemplates: resolvedTemplates);
  final quoteRepo =
      quoteRepository ?? FakeQuoteRepository(initialQuotes: quotes);
  final clausesRepo =
      clauseRepository ?? FakeContractClauseRepository(initialClauses: clauses);
  final libraryRepo =
      clauseLibraryRepository ??
      FakeContractClauseLibraryRepository(initialItems: libraryItems);

  final container = ProviderContainer(
    overrides: [
      ...contractsRepositoryOverrides(
        contractRepository: contractRepo,
        templateRepository: templateRepo,
        quoteRepository: quoteRepo,
        clauseRepository: clausesRepo,
        clauseLibraryRepository: libraryRepo,
        clock: clock ?? () => DateTime(2026, 7, 17, 12),
      ),
      ...extraOverrides,
    ],
  );

  await container.read(contractProvider.future);
  await container.read(contractTemplateProvider.future);
  if (hydrateQuotes) {
    container.read(quotesProvider.notifier).hydrate(quotes);
  }
  if (initialLocation.contains('/contracts') &&
      initialLocation.startsWith('/quotes/')) {
    final quoteId = initialLocation.split('/')[2];
    await container.read(quoteContractProvider(quoteId).future);
  }

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/contracts',
        builder: (context, state) => const ContractsScreen(),
        routes: [
          GoRoute(
            path: 'templates',
            builder: (context, state) => const ContractTemplatesScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) =>
                    const ContractTemplateDetailScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => ContractTemplateDetailScreen(
                  templateId: state.pathParameters['id'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'clauses',
            builder: (context, state) => const ContractClauseLibraryScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                ContractDetailScreen(contractId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) => ContractEditorScreen(
                  contractId: state.pathParameters['id']!,
                ),
              ),
              GoRoute(
                path: 'pdf',
                builder: (context, state) => ContractPdfPreviewScreen(
                  contractId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/quotes/:id/contracts',
        builder: (context, state) =>
            QuoteContractsScreen(quoteId: state.pathParameters['id']!),
      ),
    ],
  );

  await tester.binding.setSurfaceSize(const Size(1280, 900));
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        scaffoldMessengerKey: EventProApp.scaffoldMessengerKey,
        locale: const Locale('pt', 'BR'),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();

  addTearDown(container.dispose);
  return container;
}
