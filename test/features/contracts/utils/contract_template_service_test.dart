import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';
import 'package:eventpro/features/contracts/models/contract_template_operation_result.dart';
import 'package:eventpro/features/contracts/utils/contract_template_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_clause_library_repository.dart';
import '../fakes/fake_contract_repository.dart';
import '../fakes/fake_contract_template_repository.dart';

void main() {
  group('ContractTemplateService', () {
    late FakeContractTemplateRepository templateRepository;
    late FakeContractRepository contractRepository;
    late FakeContractClauseLibraryRepository libraryRepository;
    late ContractTemplateService service;
    final now = DateTime(2026, 7, 17, 12);

    setUp(() {
      templateRepository = FakeContractTemplateRepository();
      contractRepository = FakeContractRepository();
      libraryRepository = FakeContractClauseLibraryRepository();
      service = ContractTemplateService(
        templateRepository: templateRepository,
        contractRepository: contractRepository,
        libraryRepository: libraryRepository,
        clock: () => now,
      );
    });

    test('creates template with normalized name and timestamps', () async {
      final result = await service.create(
        ContractTemplate(
          id: '',
          name: '  Padrão  ',
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(result.isSuccess, isTrue);
      expect(result.template!.name, 'Padrão');
      expect(result.template!.createdAt, now);
      expect(result.template!.id, isNotEmpty);
    });

    test('rejects duplicate name case-insensitively', () async {
      await service.create(
        ContractTemplate(
          id: '',
          name: 'Padrão',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final result = await service.create(
        ContractTemplate(
          id: '',
          name: 'padrão',
          createdAt: now,
          updatedAt: now,
        ),
      );
      expect(result.status, ContractTemplateOperationStatus.duplicateName);
    });

    test('activate and deactivate update active flag', () async {
      final created = await service.create(
        ContractTemplate(
          id: '',
          name: 'Padrão',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final deactivated = await service.deactivate(created.template!.id);
      expect(deactivated.template!.active, isFalse);
      final activated = await service.activate(created.template!.id);
      expect(activated.template!.active, isTrue);
    });

    test('blocks delete when template is used by a contract', () async {
      final created = await service.create(
        ContractTemplate(
          id: '',
          name: 'Padrão',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await contractRepository.insert(
        Contract(
          id: 'ctr-1',
          quoteId: 'quote-1',
          templateId: created.template!.id,
          contractNumber: 'CTR-1',
          status: ContractStatus.draft,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final result = await service.delete(created.template!.id);
      expect(result.isBlockedByUsage, isTrue);
      expect(result.blockingContractCount, 1);
    });

    test('preserves createdAt on update', () async {
      final created = await service.create(
        ContractTemplate(
          id: '',
          name: 'Padrão',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final later = now.add(const Duration(hours: 1));
      service = ContractTemplateService(
        templateRepository: templateRepository,
        contractRepository: contractRepository,
        libraryRepository: libraryRepository,
        clock: () => later,
      );

      final updated = await service.update(
        created.template!.copyWith(name: 'Premium'),
      );
      expect(updated.template!.createdAt, now);
      expect(updated.template!.updatedAt, later);
      expect(updated.template!.name, 'Premium');
    });

    test('create persists ordered clauses with mandatory flag', () async {
      libraryRepository = FakeContractClauseLibraryRepository();
      final result = await service.create(
        ContractTemplate(
          id: '',
          name: 'Casamento',
          category: ContractTemplateCategory.casamento,
          sortOrder: 2,
          clauses: [
            ContractTemplateClause(
              templateId: '',
              libraryClauseId: 'lib-1',
              position: 1,
              isMandatory: true,
              createdAt: now,
              updatedAt: now,
            ),
            ContractTemplateClause(
              templateId: '',
              libraryClauseId: 'lib-2',
              position: 2,
              isMandatory: false,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(result.isSuccess, isTrue);
      final template = result.template!;
      expect(template.category, ContractTemplateCategory.casamento);
      expect(template.sortOrder, 2);
      expect(template.clauses, hasLength(2));
      expect(template.clauses.first.libraryClauseId, 'lib-1');
      expect(template.clauses.first.position, 1);
      expect(template.clauses.first.isMandatory, isTrue);
      expect(template.clauses.last.isMandatory, isFalse);
      // O templateId das cláusulas é o id final gerado.
      expect(template.clauses.first.templateId, template.id);

      final persisted = await templateRepository.findById(template.id);
      expect(persisted!.clauses, hasLength(2));
    });

    test('update replaces the ordered clause composition', () async {
      final created = await service.create(
        ContractTemplate(
          id: '',
          name: 'Casamento',
          clauses: [
            ContractTemplateClause(
              templateId: '',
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

      final updated = await service.update(
        created.template!.copyWith(
          clauses: [
            ContractTemplateClause(
              templateId: created.template!.id,
              libraryClauseId: 'lib-2',
              position: 1,
              isMandatory: true,
              createdAt: now,
              updatedAt: now,
            ),
            ContractTemplateClause(
              templateId: created.template!.id,
              libraryClauseId: 'lib-3',
              position: 2,
              isMandatory: true,
              createdAt: now,
              updatedAt: now,
            ),
          ],
          updatedAt: now,
        ),
      );

      expect(updated.isSuccess, isTrue);
      expect(updated.template!.clauses.map((c) => c.libraryClauseId), [
        'lib-2',
        'lib-3',
      ]);
      expect(updated.template!.createdAt, created.template!.createdAt);

      final persisted = await templateRepository.findById(created.template!.id);
      expect(persisted!.clauses.map((c) => c.libraryClauseId), [
        'lib-2',
        'lib-3',
      ]);
    });

    test(
      'duplicate copies clauses, creates a unique copy name and stays active',
      () async {
        final created = await service.create(
          ContractTemplate(
            id: '',
            name: 'Casamento',
            category: ContractTemplateCategory.casamento,
            sortOrder: 2,
            clauses: [
              ContractTemplateClause(
                templateId: '',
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

        final duplicated = await service.duplicate(created.template!.id);

        expect(duplicated.isSuccess, isTrue);
        final copy = duplicated.template!;
        expect(copy.id, isNot(created.template!.id));
        expect(copy.name, 'Casamento (cópia)');
        expect(copy.active, isTrue);
        expect(copy.category, ContractTemplateCategory.casamento);
        expect(copy.clauses, hasLength(1));
        expect(copy.clauses.single.libraryClauseId, 'lib-1');
        expect(copy.clauses.single.templateId, copy.id);

        // Duplicar de novo gera nome único.
        final second = await service.duplicate(created.template!.id);
        expect(second.template!.name, 'Casamento (cópia 2)');
      },
    );

    test('duplicate returns notFound for missing template', () async {
      final result = await service.duplicate('missing');
      expect(result.status, ContractTemplateOperationStatus.notFound);
    });
  });
}
