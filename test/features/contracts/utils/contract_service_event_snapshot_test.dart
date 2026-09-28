import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_clause_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_clause_library_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_clause_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_event_snapshot_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_template_repository.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_operation_result.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/utils/contract_service.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-C — CONGELAMENTO DO EVENTO NA CRIAÇÃO DO CONTRATO.
///
/// Estes testes usam o banco Drift REAL (em memória) e o repositório real de
/// snapshot, porque é a única forma de provar o rollback: com repositórios em
/// memória, "desfazer" não existe. A transação é a do próprio banco.
void main() {
  final now = DateTime(2026, 9, 22, 16, 30);

  group('ContractService — fotografia do evento na criação do contrato', () {
    late AppDatabase database;
    late DriftQuoteRepository quoteRepository;
    late DriftContractRepository contractRepository;
    late DriftContractEventSnapshotRepository snapshotRepository;
    late DriftContractClauseRepository clauseRepository;
    late DriftContractClauseLibraryRepository libraryRepository;
    late DriftContractTemplateRepository templateRepository;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      quoteRepository = DriftQuoteRepository(database);
      contractRepository = DriftContractRepository(database);
      snapshotRepository = DriftContractEventSnapshotRepository(database);
      clauseRepository = DriftContractClauseRepository(database);
      libraryRepository = DriftContractClauseLibraryRepository(database);
      templateRepository = DriftContractTemplateRepository(database);
    });

    tearDown(() async {
      await database.close();
    });

    Quote buildQuote({
      String id = 'quote-1',
      QuoteEventSnapshot event = const QuoteEventSnapshot(
        name: '15 Anos',
        type: 'Baile de Debutantes',
        startTime: '19:00',
        endTime: '04:00',
        venueName: 'CAS Celebra',
        addressSummary: 'Av. Central, 100',
        guestCount: 200,
        honoreeName: 'Maria Vitória',
      ),
    }) {
      return Quote(
        id: id,
        number: 'IGNORED',
        status: QuoteStatus.approved,
        clientSnapshot: const QuoteClientSnapshot(
          sourceClientId: 'client-1',
          type: QuoteClientType.individual,
          displayName: 'Maria Silva',
          phone: '67999998888',
        ),
        eventSnapshot: event,
        items: const [],
        subtotalCents: 0,
        discountCents: 0,
        freightCents: 0,
        totalCents: 0,
        statusHistory: [
          QuoteStatusHistoryEntry(
            previousStatus: null,
            newStatus: QuoteStatus.approved,
            changedAt: now,
          ),
        ],
        notes: 'Nota pública',
        internalNotes: 'Nota interna',
        createdAt: now,
        updatedAt: now,
        approvedAt: now,
      );
    }

    ContractService buildService({
      ContractEventSnapshotRepository? eventSnapshotRepository,
      ContractClauseRepository? contractClauseRepository,
    }) {
      return ContractService(
        contractRepository: contractRepository,
        templateRepository: templateRepository,
        quoteRepository: quoteRepository,
        clauseRepository: contractClauseRepository ?? clauseRepository,
        libraryRepository: libraryRepository,
        eventSnapshotRepository: eventSnapshotRepository ?? snapshotRepository,
        runInTransaction: <T>(Future<T> Function() action) =>
            database.transaction(action),
        clock: () => now,
      );
    }

    Future<void> seedQuote(Quote quote) => quoteRepository.insert(quote);

    test('create congela os dados do evento do orçamento, honoreeName incluso',
        () async {
      await seedQuote(buildQuote());

      final result = await buildService().create(quoteId: 'quote-1');
      expect(result.isSuccess, isTrue);

      final snapshot = await snapshotRepository.findByContractId(
        result.contract!.id,
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.contractId, result.contract!.id);
      expect(snapshot.name, '15 Anos');
      expect(snapshot.type, 'Baile de Debutantes');
      expect(snapshot.startTime, '19:00');
      expect(snapshot.endTime, '04:00');
      expect(snapshot.venueName, 'CAS Celebra');
      expect(snapshot.addressSummary, 'Av. Central, 100');
      expect(snapshot.guestCount, 200);
      expect(snapshot.honoreeName, 'Maria Vitória');
      expect(
        snapshot.frozenAt,
        now,
        reason: 'congelada no mesmo instante do contrato',
      );
    });

    test('create preserva a data do evento do orçamento', () async {
      await seedQuote(
        buildQuote(
          event: QuoteEventSnapshot(
            name: 'Casamento',
            date: DateTime(2026, 12, 19),
          ),
        ),
      );

      final result = await buildService().create(quoteId: 'quote-1');

      final snapshot = await snapshotRepository.findByContractId(
        result.contract!.id,
      );
      expect(snapshot!.date, DateTime(2026, 12, 19));
    });

    test('orçamento sem homenageado congela o campo como nulo', () async {
      await seedQuote(
        buildQuote(
          event: const QuoteEventSnapshot(name: 'Casamento', guestCount: 100),
        ),
      );

      final result = await buildService().create(quoteId: 'quote-1');

      final snapshot = await snapshotRepository.findByContractId(
        result.contract!.id,
      );
      expect(snapshot!.honoreeName, isNull);
      expect(snapshot.name, 'Casamento');
      expect(snapshot.guestCount, 100);
    });

    test(
      'falha ao gravar o snapshot desfaz o contrato já inserido (rollback)',
      () async {
        await seedQuote(buildQuote());

        final result = await buildService(
          eventSnapshotRepository: _FailingSnapshotInsert(snapshotRepository),
        ).create(quoteId: 'quote-1');

        expect(result.status, ContractOperationStatus.failure);
        expect(
          await contractRepository.listByQuoteId('quote-1'),
          isEmpty,
          reason: 'a transação precisa desfazer o contrato sem fotografia',
        );
        final rows = await database.select(database.contractEventSnapshots).get();
        expect(rows, isEmpty);
      },
    );

    test(
      'falha ao copiar as cláusulas desfaz contrato e fotografia (rollback)',
      () async {
        await seedQuote(buildQuote());
        await libraryRepository.insert(
          ContractClauseLibraryItem(
            id: 'lib-1',
            title: 'Objeto',
            content: 'O presente instrumento tem por objeto...',
            active: true,
            position: 1,
            createdAt: now,
            updatedAt: now,
          ),
        );
        await templateRepository.insert(
          ContractTemplate(
            id: 'tpl-1',
            name: 'Padrão',
            active: true,
            category: ContractTemplateCategory.geral,
            sortOrder: 0,
            clauses: [
              ContractTemplateClause(
                templateId: 'tpl-1',
                libraryClauseId: 'lib-1',
                position: 1,
                isMandatory: true,
                createdAt: now,
                updatedAt: now,
              ),
            ],
            createdAt: now,
            updatedAt: now,
          ),
        );

        final result = await buildService(
          contractClauseRepository: _FailingClauseInsert(clauseRepository),
        ).create(quoteId: 'quote-1', templateId: 'tpl-1');

        expect(result.status, ContractOperationStatus.failure);
        expect(
          await contractRepository.listByQuoteId('quote-1'),
          isEmpty,
          reason: 'contrato + fotografia + cláusulas são uma unidade',
        );
        final rows = await database.select(database.contractEventSnapshots).get();
        expect(rows, isEmpty);
      },
    );

    test('criação bem-sucedida grava a fotografia e as cláusulas', () async {
      await seedQuote(buildQuote());
      await libraryRepository.insert(
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'Objeto',
          content: 'O presente instrumento tem por objeto...',
          active: true,
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await templateRepository.insert(
        ContractTemplate(
          id: 'tpl-1',
          name: 'Padrão',
          active: true,
          category: ContractTemplateCategory.geral,
          sortOrder: 0,
          clauses: [
            ContractTemplateClause(
              templateId: 'tpl-1',
              libraryClauseId: 'lib-1',
              position: 1,
              isMandatory: true,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final result = await buildService().create(
        quoteId: 'quote-1',
        templateId: 'tpl-1',
      );

      expect(result.isSuccess, isTrue);
      expect(
        await snapshotRepository.findByContractId(result.contract!.id),
        isNotNull,
      );
      expect(
        await clauseRepository.listByContractId(result.contract!.id),
        hasLength(1),
      );
    });

    test('alterar o orçamento depois não altera a fotografia do contrato',
        () async {
      await seedQuote(buildQuote());
      final result = await buildService().create(quoteId: 'quote-1');
      final contractId = result.contract!.id;

      // Correção posterior no orçamento (fluxo que o CP-D vai expor na UI).
      final stored = (await quoteRepository.findById('quote-1'))!;
      await quoteRepository.update(
        stored.copyWith(
          eventSnapshot: stored.eventSnapshot.copyWith(
            honoreeName: 'Maria Vitoria Silva',
            venueName: 'Outro Espaço',
            guestCount: 250,
          ),
        ),
      );

      final snapshot = await snapshotRepository.findByContractId(contractId);
      expect(
        snapshot!.honoreeName,
        'Maria Vitória',
        reason: 'o contrato guarda a fotografia, não o orçamento vivo',
      );
      expect(snapshot.venueName, 'CAS Celebra');
      expect(snapshot.guestCount, 200);
    });

    test('as transições de status não recriam nem alteram a fotografia',
        () async {
      await seedQuote(buildQuote());
      final service = buildService();
      final created = await service.create(quoteId: 'quote-1');
      final contractId = created.contract!.id;
      final frozen = await snapshotRepository.findByContractId(contractId);

      await service.applyGenerated(contractId);
      await service.applySent(contractId);
      await service.applySigned(contractId);

      expect(
        await snapshotRepository.findByContractId(contractId),
        frozen,
        reason: 'a fotografia é imutável: gravada uma vez, na criação',
      );
    });

    test('contrato recusado pelo orçamento não cria fotografia', () async {
      final draftQuote = buildQuote();
      await quoteRepository.insert(
        Quote(
          id: 'quote-draft',
          number: draftQuote.number,
          status: QuoteStatus.draft,
          clientSnapshot: draftQuote.clientSnapshot,
          eventSnapshot: draftQuote.eventSnapshot,
          items: const [],
          subtotalCents: 0,
          discountCents: 0,
          freightCents: 0,
          totalCents: 0,
          statusHistory: draftQuote.statusHistory,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final result = await buildService().create(quoteId: 'quote-draft');

      expect(result.status, ContractOperationStatus.quoteNotApproved);
      final rows = await database.select(database.contractEventSnapshots).get();
      expect(rows, isEmpty);
    });
  });
}

/// Repositório real com a escrita sabotada: simula a falha do congelamento
/// para provar que a transação desfaz o contrato já inserido.
class _FailingSnapshotInsert implements ContractEventSnapshotRepository {
  _FailingSnapshotInsert(this._delegate);

  final ContractEventSnapshotRepository _delegate;

  @override
  Future<ContractEventSnapshot?> findByContractId(String contractId) =>
      _delegate.findByContractId(contractId);

  @override
  Future<void> insert(ContractEventSnapshot snapshot) async {
    throw StateError('falha simulada no congelamento do evento');
  }
}

/// Repositório real com a cópia de cláusulas sabotada: prova que a unidade
/// contrato + fotografia + cláusulas é realmente atômica.
class _FailingClauseInsert implements ContractClauseRepository {
  _FailingClauseInsert(this._delegate);

  final ContractClauseRepository _delegate;

  @override
  Future<List<ContractClause>> listByContractId(String contractId) =>
      _delegate.listByContractId(contractId);

  @override
  Future<ContractClause?> findById(String id) => _delegate.findById(id);

  @override
  Future<void> insert(ContractClause clause) async {
    throw StateError('falha simulada na cópia das cláusulas');
  }

  @override
  Future<void> update(ContractClause clause) => _delegate.update(clause);

  @override
  Future<void> delete(String id) => _delegate.delete(id);

  @override
  Future<void> replaceOrder({
    required String contractId,
    required List<ContractClause> clauses,
  }) => _delegate.replaceOrder(contractId: contractId, clauses: clauses);
}
