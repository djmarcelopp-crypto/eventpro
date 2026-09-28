import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_operation_result.dart';
import 'package:eventpro/features/contracts/utils/contract_clause_library_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_clause_library_repository.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12);

  group('ContractClauseLibraryService', () {
    late FakeContractClauseLibraryRepository repository;
    late ContractClauseLibraryService service;

    setUp(() {
      repository = FakeContractClauseLibraryRepository();
      service = ContractClauseLibraryService(
        repository: repository,
        clock: () => now,
      );
    });

    test('create stores a library clause with auto position', () async {
      final result = await service.create(
        title: 'DA CONTRATAÇÃO',
        content: 'Cláusula padrão de contratação.',
      );

      expect(result.isSuccess, isTrue);
      expect(result.item, isNotNull);
      expect(result.item!.position, 0);
      expect(result.item!.active, isTrue);

      final all = await repository.listAll();
      expect(all, hasLength(1));
      expect(all.first.title, 'DA CONTRATAÇÃO');
    });

    test('create rejects blank title/content', () async {
      final result = await service.create(title: '', content: ' ');

      expect(
        result.status,
        ContractClauseLibraryOperationStatus.validationFailed,
      );
      expect(await repository.listAll(), isEmpty);
    });

    test('update edits title/content keeping id and position', () async {
      await service.create(title: 'Antes', content: 'Conteúdo antigo');
      final created = (await repository.listAll()).first;

      final result = await service.update(
        id: created.id,
        title: 'Depois',
        content: 'Conteúdo novo',
      );

      expect(result.isSuccess, isTrue);
      final updated = (await repository.listAll()).first;
      expect(updated.title, 'Depois');
      expect(updated.content, 'Conteúdo novo');
      expect(updated.id, created.id);
      expect(updated.position, created.position);
    });

    test('setActive activates/deactivates', () async {
      await service.create(title: 'Cláusula', content: 'Conteúdo');
      final created = (await repository.listAll()).first;
      expect(created.active, isTrue);

      final deactivated = await service.setActive(
        id: created.id,
        active: false,
      );
      expect(deactivated.isSuccess, isTrue);
      expect((await repository.listAll()).first.active, isFalse);

      final activated = await service.setActive(id: created.id, active: true);
      expect(activated.isSuccess, isTrue);
      expect((await repository.listAll()).first.active, isTrue);
    });

    test('search filters by title and content', () async {
      await service.create(
        title: 'DA CONTRATAÇÃO',
        content: 'Objeto do contrato',
      );
      await service.create(
        title: 'DO CANCELAMENTO',
        content: 'Rescisão antecipada',
      );

      final byTitle = await service.search('CONTRATAÇÃO');
      expect(byTitle, hasLength(1));
      expect(byTitle.first.title, 'DA CONTRATAÇÃO');

      final byContent = await service.search('rescisão');
      expect(byContent, hasLength(1));
      expect(byContent.first.title, 'DO CANCELAMENTO');

      final none = await service.search('inexistente');
      expect(none, isEmpty);
    });

    test('delete removes the item from the library', () async {
      await service.create(title: 'Cláusula', content: 'Conteúdo');
      final created = (await repository.listAll()).first;

      final result = await service.delete(created.id);

      expect(result.status, ContractClauseLibraryOperationStatus.deleted);
      expect(await repository.listAll(), isEmpty);
    });

    test('update of missing item returns notFound', () async {
      final result = await service.update(
        id: 'missing',
        title: 'Título',
        content: 'Conteúdo',
      );

      expect(result.status, ContractClauseLibraryOperationStatus.notFound);
    });

    test('listActive returns only active items in order', () async {
      await service.create(title: 'A', content: '1');
      final first = (await repository.listAll()).first;
      await service.create(title: 'B', content: '2');
      await service.setActive(id: first.id, active: false);

      final active = await service.listActive();
      expect(active.map((item) => item.title), ['B']);
    });

    test('listAll sorts by position', () async {
      final items = [
        ContractClauseLibraryItem(
          id: 'a',
          title: 'A',
          content: '1',
          position: 2,
          createdAt: now,
          updatedAt: now,
        ),
        ContractClauseLibraryItem(
          id: 'b',
          title: 'B',
          content: '2',
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
        ContractClauseLibraryItem(
          id: 'c',
          title: 'C',
          content: '3',
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
      ];
      repository = FakeContractClauseLibraryRepository(initialItems: items);
      service = ContractClauseLibraryService(
        repository: repository,
        clock: () => now,
      );

      final all = await service.listAll();
      expect(all.map((item) => item.id), ['b', 'c', 'a']);
    });

    test('create stores summary and applicability', () async {
      final result = await service.create(
        title: 'USO DE IMAGEM',
        content: 'Texto completo.',
        summary: 'Resumo curto.',
        applicability: ContractClauseApplicability.casamento,
      );

      expect(result.isSuccess, isTrue);
      final stored = (await repository.listAll()).first;
      expect(stored.summary, 'Resumo curto.');
      expect(stored.applicability, ContractClauseApplicability.casamento);
      expect(stored.displaySummary, 'Resumo curto.');
    });

    test('create normalizes blank summary to null', () async {
      final result = await service.create(
        title: 'FORO',
        content: 'Foro competente.',
        summary: '   ',
      );

      expect(result.isSuccess, isTrue);
      final stored = (await repository.listAll()).first;
      expect(stored.summary, isNull);
      expect(stored.applicability, ContractClauseApplicability.todos);
      // Sem resumo, o texto exibido cai para o conteúdo completo.
      expect(stored.displaySummary, 'Foro competente.');
    });

    test('update changes summary and applicability', () async {
      await service.create(
        title: 'Cláusula',
        content: 'Conteúdo',
        summary: 'Antes',
        applicability: ContractClauseApplicability.todos,
      );
      final created = (await repository.listAll()).first;

      final result = await service.update(
        id: created.id,
        title: 'Cláusula',
        content: 'Conteúdo',
        summary: 'Depois',
        applicability: ContractClauseApplicability.show,
      );

      expect(result.isSuccess, isTrue);
      final updated = (await repository.listAll()).first;
      expect(updated.summary, 'Depois');
      expect(updated.applicability, ContractClauseApplicability.show);
      expect(updated.id, created.id);
    });

    test(
      'listByApplicability filters by category and keeps all for todos',
      () async {
        await service.create(
          title: 'Geral',
          content: '1',
          applicability: ContractClauseApplicability.todos,
        );
        await service.create(
          title: 'Casamento',
          content: '2',
          applicability: ContractClauseApplicability.casamento,
        );
        await service.create(
          title: 'Corporativo',
          content: '3',
          applicability: ContractClauseApplicability.corporativo,
        );

        final all = await service.listByApplicability(null);
        expect(all, hasLength(3));

        final allViaTodos = await service.listByApplicability(
          ContractClauseApplicability.todos,
        );
        expect(allViaTodos, hasLength(3));

        final weddings = await service.listByApplicability(
          ContractClauseApplicability.casamento,
        );
        expect(weddings.map((item) => item.title), ['Casamento']);

        final none = await service.listByApplicability(
          ContractClauseApplicability.formatura,
        );
        expect(none, isEmpty);
      },
    );

    test(
      'seedIfEmpty seeds the 16 initial clauses once (idempotent)',
      () async {
        await service.seedIfEmpty();
        final seeded = await repository.listAll();
        expect(seeded, hasLength(16));
        expect(seeded.first.position, 1);
        expect(seeded.last.position, 16);
        expect(seeded.map((item) => item.id).toSet(), hasLength(16));

        // Segunda chamada não duplica nem altera.
        await service.seedIfEmpty();
        expect(await repository.listAll(), hasLength(16));
      },
    );

    test('seedIfEmpty skips when the library already has clauses', () async {
      await service.create(title: 'Custom', content: 'Conteúdo');
      await service.seedIfEmpty();
      final all = await repository.listAll();
      expect(all, hasLength(1));
      expect(all.first.title, 'Custom');
    });
  });
}
