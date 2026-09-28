import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_operation_result.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/utils/contract_clause_service.dart';
import 'package:eventpro/features/contracts/utils/contract_recommended_clauses_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../contracts/contracts_test_helpers.dart';
import '../../contracts/fakes/fake_contract_clause_repository.dart';
import '../../contracts/fakes/fake_contract_repository.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12);

  group('ContractClauseService', () {
    late FakeContractRepository contractRepository;
    late FakeContractClauseRepository clauseRepository;
    late ContractClauseService service;

    setUp(() {
      contractRepository = FakeContractRepository(
        initialContracts: [
          buildTestContract(id: 'ctr-1', status: ContractStatus.generated),
          buildTestContract(id: 'ctr-sent', status: ContractStatus.sent),
          buildTestContract(id: 'ctr-signed', status: ContractStatus.signed),
        ],
      );
      clauseRepository = FakeContractClauseRepository();
      service = ContractClauseService(
        contractRepository: contractRepository,
        clauseRepository: clauseRepository,
        clock: () => now,
      );
    });

    test('addSpecificClause creates a real clause at the end', () async {
      final result = await service.addSpecificClause(
        contractId: 'ctr-1',
        title: 'Da execução',
        content: 'A contratada executará os serviços no local combinado.',
      );

      expect(result.isSuccess, isTrue);
      expect(result.clause, isNotNull);
      expect(result.clause!.contractId, 'ctr-1');
      expect(result.clause!.position, 1);
      expect(result.clause!.sourceLibraryId, isNull);

      final clauses = await clauseRepository.listByContractId('ctr-1');
      expect(clauses, hasLength(1));
      expect(clauses.first.title, 'Da execução');
    });

    test('addSpecificClause rejects blank title/content', () async {
      final result = await service.addSpecificClause(
        contractId: 'ctr-1',
        title: '   ',
        content: '',
      );

      expect(result.status, ContractClauseOperationStatus.validationFailed);
      expect(result.errors, isNotEmpty);
      expect(await clauseRepository.listByContractId('ctr-1'), isEmpty);
    });

    test(
      'addFromLibrary copies the library clause into the contract',
      () async {
        final result = await service.addFromLibrary(
          contractId: 'ctr-1',
          libraryItem: const ContractClauseLibraryItemSource(
            id: 'lib-1',
            title: 'DA CONTRATAÇÃO',
            content: 'Cláusula padrão da biblioteca.',
          ),
        );

        expect(result.isSuccess, isTrue);
        expect(result.clause, isNotNull);
        expect(result.clause!.sourceLibraryId, 'lib-1');
        expect(result.clause!.position, 1);
        expect(result.clause!.title, 'DA CONTRATAÇÃO');
        expect(result.clause!.content, 'Cláusula padrão da biblioteca.');

        // Cópia real: conteúdo independente da biblioteca.
        final stored = await clauseRepository.findById(result.clause!.id);
        expect(stored!.content, 'Cláusula padrão da biblioteca.');
      },
    );

    test('addFromLibrary rejects inactive library items', () async {
      final result = await service.addFromLibrary(
        contractId: 'ctr-1',
        libraryItem: const ContractClauseLibraryItemSource(
          id: 'lib-inactive',
          title: 'Inativa',
          content: 'Conteúdo',
          active: false,
        ),
      );

      expect(result.status, ContractClauseOperationStatus.libraryItemInactive);
      expect(await clauseRepository.listByContractId('ctr-1'), isEmpty);
    });

    test(
      'updateClause edits title and content preserving the library origin',
      () async {
        await clauseRepository.insert(
          ContractClause(
            id: 'cl-1',
            contractId: 'ctr-1',
            sourceLibraryId: 'lib-1',
            position: 1,
            title: 'DA CONTRATAÇÃO',
            content: 'Texto original.',
            editedFromLibrary: false,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final result = await service.updateClause(
          contractId: 'ctr-1',
          clauseId: 'cl-1',
          title: 'DA CONTRATAÇÃO E DO OBJETO',
          content: 'Texto ajustado.',
        );

        expect(result.isSuccess, isTrue);
        expect(result.clause!.title, 'DA CONTRATAÇÃO E DO OBJETO');
        expect(result.clause!.content, 'Texto ajustado.');
        expect(result.clause!.isFromLibrary, isTrue);
        expect(result.clause!.editedFromLibrary, isTrue);
      },
    );

    test('removeClause deletes and renumbers remaining clauses', () async {
      await clauseRepository.insert(
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'Primeira',
          content: 'A',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await clauseRepository.insert(
        ContractClause(
          id: 'cl-2',
          contractId: 'ctr-1',
          position: 2,
          title: 'Segunda',
          content: 'B',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await clauseRepository.insert(
        ContractClause(
          id: 'cl-3',
          contractId: 'ctr-1',
          position: 3,
          title: 'Terceira',
          content: 'C',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final result = await service.removeClause(
        contractId: 'ctr-1',
        clauseId: 'cl-2',
      );

      expect(result.isSuccess, isTrue);
      final remaining = await clauseRepository.listByContractId('ctr-1');
      expect(remaining.map((c) => c.title), ['Primeira', 'Terceira']);
      expect(remaining.map((c) => c.position), [1, 2]);
    });

    test('moveClause reorders clauses and persists positions', () async {
      for (var i = 1; i <= 3; i++) {
        await clauseRepository.insert(
          ContractClause(
            id: 'cl-$i',
            contractId: 'ctr-1',
            position: i,
            title: 'Cláusula $i',
            content: 'Conteúdo $i',
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      // Move a 3ª cláusula para a posição 1.
      final result = await service.moveClause(
        contractId: 'ctr-1',
        clauseId: 'cl-3',
        targetPosition: 1,
      );

      expect(result.isSuccess, isTrue);
      final stored = await clauseRepository.listByContractId('ctr-1');
      expect(stored.map((c) => c.title), [
        'Cláusula 3',
        'Cláusula 1',
        'Cláusula 2',
      ]);
      expect(stored.map((c) => c.position), [1, 2, 3]);
    });

    test('signed contract is totally frozen', () async {
      final result = await service.addSpecificClause(
        contractId: 'ctr-signed',
        title: 'Cláusula',
        content: 'Conteúdo',
      );

      expect(result.status, ContractClauseOperationStatus.contractFrozen);
      expect(await clauseRepository.listByContractId('ctr-signed'), isEmpty);
    });

    test('sent contract is not editable', () async {
      final result = await service.addSpecificClause(
        contractId: 'ctr-sent',
        title: 'Cláusula',
        content: 'Conteúdo',
      );

      expect(result.status, ContractClauseOperationStatus.contractNotEditable);
    });

    test('missing contract returns contractNotFound', () async {
      final result = await service.addSpecificClause(
        contractId: 'ctr-missing',
        title: 'Cláusula',
        content: 'Conteúdo',
      );

      expect(result.status, ContractClauseOperationStatus.contractNotFound);
    });

    test(
      'addRecommendedClauses copies sources without duplicating existing',
      () async {
        await clauseRepository.insert(
          ContractClause(
            id: 'cl-existente',
            contractId: 'ctr-1',
            sourceLibraryId: 'lib-1',
            position: 1,
            title: 'OBJETO',
            content: 'Já existe.',
            createdAt: now,
            updatedAt: now,
          ),
        );

        final result = await service.addRecommendedClauses(
          contractId: 'ctr-1',
          sources: const [
            RecommendedClauseSource(
              libraryId: 'lib-1',
              title: 'OBJETO',
              content: 'Já existe.',
            ),
            RecommendedClauseSource(
              libraryId: 'lib-2',
              title: 'VALOR',
              content: 'Nova cópia.',
            ),
          ],
        );

        expect(result.isSuccess, isTrue);
        final stored = await clauseRepository.listByContractId('ctr-1');
        expect(stored, hasLength(2));
        expect(stored.map((c) => c.sourceLibraryId).toSet(), {
          'lib-1',
          'lib-2',
        });
        final copied = stored.firstWhere((c) => c.sourceLibraryId == 'lib-2');
        expect(copied.position, 2);
        expect(copied.content, 'Nova cópia.');
      },
    );

    test('addRecommendedClauses respects frozen and sent contracts', () async {
      final frozen = await service.addRecommendedClauses(
        contractId: 'ctr-signed',
        sources: const [
          RecommendedClauseSource(
            libraryId: 'lib-1',
            title: 'OBJETO',
            content: 'Conteúdo',
          ),
        ],
      );
      expect(frozen.status, ContractClauseOperationStatus.contractFrozen);

      final sent = await service.addRecommendedClauses(
        contractId: 'ctr-sent',
        sources: const [
          RecommendedClauseSource(
            libraryId: 'lib-1',
            title: 'OBJETO',
            content: 'Conteúdo',
          ),
        ],
      );
      expect(sent.status, ContractClauseOperationStatus.contractNotEditable);
    });

    test('edit policy: only draft/generated are editable', () {
      expect(ContractClauseEditPolicy.isEditable(ContractStatus.draft), isTrue);
      expect(
        ContractClauseEditPolicy.isEditable(ContractStatus.generated),
        isTrue,
      );
      expect(ContractClauseEditPolicy.isEditable(ContractStatus.sent), isFalse);
      expect(
        ContractClauseEditPolicy.isEditable(ContractStatus.signed),
        isFalse,
      );
      expect(ContractClauseEditPolicy.isFrozen(ContractStatus.signed), isTrue);
    });
  });
}
