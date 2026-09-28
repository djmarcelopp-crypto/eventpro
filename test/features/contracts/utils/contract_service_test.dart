import 'package:eventpro/features/contracts/models/contract_operation_result.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/utils/contract_service.dart';
import 'package:eventpro/features/contracts/utils/contract_write_transaction.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import '../fakes/fake_contract_clause_library_repository.dart';
import '../fakes/fake_contract_clause_repository.dart';
import '../fakes/fake_contract_event_snapshot_repository.dart';
import '../fakes/fake_contract_repository.dart';
import '../fakes/fake_contract_template_repository.dart';

void main() {
  group('ContractService', () {    late FakeContractRepository contractRepository;
    late FakeContractTemplateRepository templateRepository;
    late FakeQuoteRepository quoteRepository;
    late FakeContractClauseRepository clauseRepository;
    late FakeContractClauseLibraryRepository libraryRepository;
    late FakeContractEventSnapshotRepository eventSnapshotRepository;
    late ContractService service;
    final now = DateTime(2026, 7, 17, 12);

    Quote buildQuote({
      String id = 'quote-1',
      QuoteStatus status = QuoteStatus.approved,
    }) {
      return Quote(
        id: id,
        number: 'ORC-2026-0001',
        status: status,
        clientSnapshot: const QuoteClientSnapshot(
          sourceClientId: 'c1',
          type: QuoteClientType.individual,
          displayName: 'Cliente',
          phone: '67999990000',
        ),
        eventSnapshot: const QuoteEventSnapshot(name: 'Evento'),
        items: const [],
        subtotalCents: 0,
        discountCents: 0,
        freightCents: 0,
        totalCents: 0,
        statusHistory: [
          QuoteStatusHistoryEntry(
            previousStatus: null,
            newStatus: status,
            changedAt: now,
          ),
        ],
        createdAt: now,
        updatedAt: now,
        approvedAt: status == QuoteStatus.approved ? now : null,
      );
    }

    setUp(() async {
      contractRepository = FakeContractRepository();
      templateRepository = FakeContractTemplateRepository(
        initialTemplates: [
          ContractTemplate(
            id: 'tpl-1',
            name: 'Padrão',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );
      quoteRepository = FakeQuoteRepository(initialQuotes: [buildQuote()]);
      clauseRepository = FakeContractClauseRepository();
      libraryRepository = FakeContractClauseLibraryRepository();
      eventSnapshotRepository = FakeContractEventSnapshotRepository();
      service = ContractService(
        contractRepository: contractRepository,
        templateRepository: templateRepository,
        quoteRepository: quoteRepository,
        clauseRepository: clauseRepository,
        libraryRepository: libraryRepository,
        eventSnapshotRepository: eventSnapshotRepository,
        runInTransaction: directContractWrite,
        clock: () => now,
      );
    });

    test(
      'creates draft contract for existing quote with generated number',
      () async {
        final result = await service.create(
          quoteId: 'quote-1',
          templateId: 'tpl-1',
        );
        expect(result.isSuccess, isTrue);
        expect(result.contract!.status, ContractStatus.draft);
        expect(result.contract!.contractNumber, 'CTR-2026-0001');
        expect(result.contract!.createdAt, now);
      },
    );

    test('rejects missing quote and inactive template', () async {
      expect(
        (await service.create(quoteId: 'missing')).status,
        ContractOperationStatus.quoteNotFound,
      );

      await templateRepository.update(
        (await templateRepository.findById('tpl-1'))!.copyWith(active: false),
      );
      expect(
        (await service.create(quoteId: 'quote-1', templateId: 'tpl-1')).status,
        ContractOperationStatus.templateInactive,
      );
    });

    test('apply* persists timestamps and preserves createdAt', () async {
      final created = await service.create(quoteId: 'quote-1');
      final id = created.contract!.id;
      final createdAt = created.contract!.createdAt;

      final generated = await service.applyGenerated(id);
      expect(generated.contract!.status, ContractStatus.generated);
      expect(generated.contract!.generatedAt, now);
      expect(generated.contract!.createdAt, createdAt);

      final sent = await service.applySent(id);
      expect(sent.contract!.status, ContractStatus.sent);
      expect(sent.contract!.sentAt, now);
      expect(sent.contract!.createdAt, createdAt);

      final signed = await service.applySigned(id);
      expect(signed.contract!.status, ContractStatus.signed);
      expect(signed.contract!.signedAt, now);
      expect(signed.contract!.createdAt, createdAt);
    });

    test('apply* returns notFound for missing contract', () async {
      expect(
        (await service.applyGenerated('missing')).status,
        ContractOperationStatus.notFound,
      );
      expect(
        (await service.applyCancelled('missing')).status,
        ContractOperationStatus.notFound,
      );
    });

    test('applyCancelled and applyExpired persist terminal statuses', () async {
      final draft = await service.create(quoteId: 'quote-1');
      final cancelled = await service.applyCancelled(draft.contract!.id);
      expect(cancelled.contract!.status, ContractStatus.cancelled);
      expect(cancelled.contract!.updatedAt, now);

      final second = await service.create(quoteId: 'quote-1');
      await service.applyGenerated(second.contract!.id);
      await service.applySent(second.contract!.id);
      final expired = await service.applyExpired(second.contract!.id);
      expect(expired.contract!.status, ContractStatus.expired);
    });

    test('rejects duplicate contract number', () async {
      await service.create(quoteId: 'quote-1', contractNumber: 'CTR-CUSTOM');
      final duplicate = await service.create(
        quoteId: 'quote-1',
        contractNumber: 'ctr-custom',
      );
      expect(duplicate.status, ContractOperationStatus.duplicateNumber);
    });

    test('rejects generating a contract from a non-approved quote', () async {
      await quoteRepository.update(buildQuote(status: QuoteStatus.draft));
      final result = await service.create(quoteId: 'quote-1');
      expect(result.status, ContractOperationStatus.quoteNotApproved);
      expect(result.isSuccess, isFalse);
    });

    test(
      'rejects generating a duplicate active contract for a quote',
      () async {
        final first = await service.create(quoteId: 'quote-1');
        await service.applyGenerated(first.contract!.id);
        await service.applySent(first.contract!.id);

        final duplicate = await service.create(quoteId: 'quote-1');
        expect(
          duplicate.status,
          ContractOperationStatus.duplicateActiveContract,
        );
        expect(duplicate.isSuccess, isFalse);
      },
    );

    test('allows a new contract after the previous one is cancelled', () async {
      final first = await service.create(quoteId: 'quote-1');
      await service.applyCancelled(first.contract!.id);

      final result = await service.create(quoteId: 'quote-1');
      expect(result.isSuccess, isTrue);
    });

    test(
      'applyFilePath persiste o caminho do PDF e preserva os demais campos',
      () async {
        final created = await service.create(quoteId: 'quote-1');
        final id = created.contract!.id;
        final createdAt = created.contract!.createdAt;

        final result = await service.applyFilePath(
          id: id,
          filePath: '/tmp/contrato_ctr_2026_0001.pdf',
        );

        expect(result.isSuccess, isTrue);
        expect(result.contract!.filePath, '/tmp/contrato_ctr_2026_0001.pdf');
        expect(result.contract!.status, ContractStatus.draft);
        expect(result.contract!.createdAt, createdAt);
        expect(result.contract!.updatedAt, now);

        // Regeneração substitui o caminho pelo arquivo mais recente.
        final regenerated = await service.applyFilePath(
          id: id,
          filePath: '/tmp/contrato_ctr_2026_0001_v2.pdf',
        );
        expect(
          regenerated.contract!.filePath,
          '/tmp/contrato_ctr_2026_0001_v2.pdf',
        );
      },
    );

    test('applyFilePath retorna notFound para contrato inexistente', () async {
      expect(
        (await service.applyFilePath(
          id: 'missing',
          filePath: '/tmp/x.pdf',
        )).status,
        ContractOperationStatus.notFound,
      );
    });

    test(
      'deletes a draft / generated / cancelled contract (política de exclusão)',
      () async {
        for (final status in [
          ContractStatus.draft,
          ContractStatus.generated,
          ContractStatus.cancelled,
        ]) {
          final created = await service.create(quoteId: 'quote-1');
          if (status == ContractStatus.generated) {
            await service.applyGenerated(created.contract!.id);
          } else if (status == ContractStatus.cancelled) {
            await service.applyCancelled(created.contract!.id);
          }
          final result = await service.delete(created.contract!.id);
          expect(
            result.status,
            ContractOperationStatus.deleted,
            reason: 'esperado excluir ${status.name}',
          );
          expect(result.isDeleted, isTrue);
          expect(
            await contractRepository.findById(created.contract!.id),
            isNull,
          );
        }
      },
    );

    test('blocks deletion of sent contracts (política de exclusão)', () async {
      final created = await service.create(quoteId: 'quote-1');
      await service.applyGenerated(created.contract!.id);
      await service.applySent(created.contract!.id);

      final result = await service.delete(created.contract!.id);
      expect(result.status, ContractOperationStatus.cannotDeleteSent);
      // O contrato permanece na base.
      expect(
        await contractRepository.findById(created.contract!.id),
        isNotNull,
      );
    });

    test('blocks deletion of signed contracts (nunca exclui)', () async {
      final created = await service.create(quoteId: 'quote-1');
      await service.applyGenerated(created.contract!.id);
      await service.applySent(created.contract!.id);
      await service.applySigned(created.contract!.id);

      final result = await service.delete(created.contract!.id);
      expect(result.status, ContractOperationStatus.cannotDeleteSigned);
      expect(
        await contractRepository.findById(created.contract!.id),
        isNotNull,
      );
    });

    test(
      'blocks deletion of expired contracts nesta fase (política de exclusão)',
      () async {
        final created = await service.create(quoteId: 'quote-1');
        await service.applyGenerated(created.contract!.id);
        await service.applySent(created.contract!.id);
        await service.applyExpired(created.contract!.id);

        final result = await service.delete(created.contract!.id);
        expect(result.status, ContractOperationStatus.cannotDeleteExpired);
        expect(
          await contractRepository.findById(created.contract!.id),
          isNotNull,
        );
      },
    );

    test('delete retorna notFound para contrato inexistente', () async {
      expect(
        (await service.delete('missing')).status,
        ContractOperationStatus.notFound,
      );
    });
  });

  group('ContractService.create a partir de modelo (cópia independente)', () {
    late FakeContractRepository contractRepository;
    late FakeContractTemplateRepository templateRepository;
    late FakeQuoteRepository quoteRepository;
    late FakeContractClauseRepository clauseRepository;
    late FakeContractClauseLibraryRepository libraryRepository;
    late FakeContractEventSnapshotRepository eventSnapshotRepository;
    late ContractService service;
    final now = DateTime(2026, 7, 17, 12);

    Quote buildQuote({String id = 'quote-1', String? eventType}) {
      return Quote(
        id: id,
        number: 'ORC-2026-0001',
        status: QuoteStatus.approved,
        clientSnapshot: const QuoteClientSnapshot(
          sourceClientId: 'c1',
          type: QuoteClientType.individual,
          displayName: 'Cliente',
          phone: '67999990000',
        ),
        eventSnapshot: QuoteEventSnapshot(name: 'Evento', type: eventType),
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
        createdAt: now,
        updatedAt: now,
        approvedAt: now,
      );
    }

    ContractClauseLibraryItem libraryItem(
      String id,
      String title,
      int position,
    ) {
      return ContractClauseLibraryItem(
        id: id,
        title: title,
        content: 'Conteúdo da cláusula $title.',
        active: true,
        position: position,
        createdAt: now,
        updatedAt: now,
      );
    }

    ContractTemplateClause refClause(
      String templateId,
      String libraryId,
      int position,
    ) {
      return ContractTemplateClause(
        templateId: templateId,
        libraryClauseId: libraryId,
        position: position,
        isMandatory: true,
        createdAt: now,
        updatedAt: now,
      );
    }

    setUp(() {
      contractRepository = FakeContractRepository();
      templateRepository = FakeContractTemplateRepository();
      quoteRepository = FakeQuoteRepository(initialQuotes: [buildQuote()]);
      clauseRepository = FakeContractClauseRepository();
      libraryRepository = FakeContractClauseLibraryRepository(
        initialItems: [
          libraryItem('lib-1', 'Objeto', 1),
          libraryItem('lib-2', 'Valor', 2),
          libraryItem('lib-3', 'Foro', 3),
        ],
      );
      eventSnapshotRepository = FakeContractEventSnapshotRepository();
      service = ContractService(
        contractRepository: contractRepository,
        templateRepository: templateRepository,
        quoteRepository: quoteRepository,
        clauseRepository: clauseRepository,
        libraryRepository: libraryRepository,
        eventSnapshotRepository: eventSnapshotRepository,
        runInTransaction: directContractWrite,
        clock: () => now,
      );
    });

    test(
      'create from template copies ordered clauses into the contract',
      () async {
        final template = ContractTemplate(
          id: 'tpl-1',
          name: 'Casamento',
          category: ContractTemplateCategory.casamento,
          active: true,
          clauses: [
            refClause('tpl-1', 'lib-3', 1),
            refClause('tpl-1', 'lib-1', 2),
          ],
          createdAt: now,
          updatedAt: now,
        );
        await templateRepository.insert(template);

        final result = await service.create(
          quoteId: 'quote-1',
          templateId: 'tpl-1',
        );

        expect(result.isSuccess, isTrue);
        final clauses = await clauseRepository.listByContractId(
          result.contract!.id,
        );
        expect(clauses, hasLength(2));
        // Ordem preservada e cópia com origem rastreada.
        expect(clauses[0].position, 1);
        expect(clauses[0].sourceLibraryId, 'lib-3');
        expect(clauses[0].title, 'Foro');
        expect(clauses[1].position, 2);
        expect(clauses[1].sourceLibraryId, 'lib-1');
        expect(clauses[1].title, 'Objeto');
        // O contrato guarda o templateId mas é independente.
        expect(result.contract!.templateId, 'tpl-1');
      },
    );

    test(
      'changing the template later does not change existing contracts',
      () async {
        final template = ContractTemplate(
          id: 'tpl-1',
          name: 'Casamento',
          active: true,
          clauses: [refClause('tpl-1', 'lib-1', 1)],
          createdAt: now,
          updatedAt: now,
        );
        await templateRepository.insert(template);

        final created = await service.create(
          quoteId: 'quote-1',
          templateId: 'tpl-1',
        );
        final before = await clauseRepository.listByContractId(
          created.contract!.id,
        );

        // Modelo alterado: nova cláusula adicionada e a original trocada.
        final updatedTemplate = template.copyWith(
          clauses: [
            refClause('tpl-1', 'lib-2', 1),
            refClause('tpl-1', 'lib-3', 2),
          ],
          updatedAt: now.add(const Duration(days: 1)),
        );
        await templateRepository.update(updatedTemplate);

        final after = await clauseRepository.listByContractId(
          created.contract!.id,
        );
        expect(after, before);
        expect(after.single.sourceLibraryId, 'lib-1');
        expect(after.single.title, 'Objeto');
      },
    );

    test(
      'changing a contract clause does not change the template or library',
      () async {
        final template = ContractTemplate(
          id: 'tpl-1',
          name: 'Casamento',
          active: true,
          clauses: [refClause('tpl-1', 'lib-1', 1)],
          createdAt: now,
          updatedAt: now,
        );
        await templateRepository.insert(template);

        final created = await service.create(
          quoteId: 'quote-1',
          templateId: 'tpl-1',
        );
        final contractClause = (await clauseRepository.listByContractId(
          created.contract!.id,
        )).single;

        await clauseRepository.update(
          contractClause.copyWith(
            title: 'Objeto (editado no contrato)',
            content: 'Conteúdo editado somente neste contrato.',
            editedFromLibrary: true,
            updatedAt: now.add(const Duration(days: 1)),
          ),
        );

        final persistedTemplate = await templateRepository.findById('tpl-1');
        expect(persistedTemplate!.clauses.single.libraryClauseId, 'lib-1');
        final libraryItem = await libraryRepository.findById('lib-1');
        expect(libraryItem!.title, 'Objeto');
        expect(
          (await clauseRepository.listByContractId(
            created.contract!.id,
          )).single.title,
          'Objeto (editado no contrato)',
        );
      },
    );

    test(
      'template without clauses creates a contract without clauses',
      () async {
        await templateRepository.insert(
          ContractTemplate(
            id: 'tpl-1',
            name: 'Vazio',
            active: true,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final result = await service.create(
          quoteId: 'quote-1',
          templateId: 'tpl-1',
        );

        expect(result.isSuccess, isTrue);
        expect(
          await clauseRepository.listByContractId(result.contract!.id),
          isEmpty,
        );
      },
    );

    test('create without template auto-copies recommended clauses from the '
        'active category template (CÓPIA AUTOMÁTICA)', () async {
      await quoteRepository.update(buildQuote(eventType: 'Casamento'));
      await templateRepository.insert(
        ContractTemplate(
          id: 'tpl-casamento',
          name: 'Casamento',
          category: ContractTemplateCategory.casamento,
          active: true,
          clauses: [
            refClause('tpl-casamento', 'lib-1', 1),
            refClause('tpl-casamento', 'lib-2', 2),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final created = await service.create(quoteId: 'quote-1');

      expect(created.isSuccess, isTrue);
      final clauses = await clauseRepository.listByContractId(
        created.contract!.id,
      );
      expect(clauses, hasLength(2));
      expect(clauses[0].sourceLibraryId, 'lib-1');
      expect(clauses[1].sourceLibraryId, 'lib-2');
      expect(clauses[0].title, 'Objeto');
    });

    test('create without template falls back to active library clauses '
        'when no category template exists', () async {
      // A biblioteca de setUp já possui lib-1, lib-2 e lib-3.
      final created = await service.create(quoteId: 'quote-1');

      expect(created.isSuccess, isTrue);
      final clauses = await clauseRepository.listByContractId(
        created.contract!.id,
      );
      expect(clauses, hasLength(3));
      expect(clauses.map((c) => c.sourceLibraryId).toList(), [
        'lib-1',
        'lib-2',
        'lib-3',
      ]);
    });
  });
}
