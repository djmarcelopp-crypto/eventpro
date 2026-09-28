import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_clause_library_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_clause_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Drift clause repositories (schema v18)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftContractRepository contractRepository;
    late DriftContractClauseRepository clauseRepository;
    late DriftContractClauseLibraryRepository libraryRepository;
    final now = DateTime(2026, 7, 17, 12);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('contract_clause_test_');
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      contractRepository = DriftContractRepository(database);
      clauseRepository = DriftContractClauseRepository(database);
      libraryRepository = DriftContractClauseLibraryRepository(database);

      await database
          .into(database.quotes)
          .insert(
            QuotesCompanion.insert(
              id: 'quote-1',
              number: 'ORC-1',
              status: 'draft',
              subtotalCents: 0,
              discountCents: 0,
              freightCents: 0,
              totalCents: 0,
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
      await contractRepository.insert(
        Contract(
          id: 'ctr-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-1',
          status: ContractStatus.generated,
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists library items and contract clauses', () async {
      await libraryRepository.insert(
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'DA CONTRATAÇÃO',
          content: 'Texto padrão.',
          summary: 'Resumo da contratação.',
          applicability: ContractClauseApplicability.casamento,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await libraryRepository.insert(
        ContractClauseLibraryItem(
          id: 'lib-2',
          title: 'DO CANCELAMENTO',
          content: 'Rescisão.',
          active: false,
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final all = await libraryRepository.listAll();
      expect(all.map((item) => item.id), ['lib-1', 'lib-2']);
      // Novos campos persistem e fazem round-trip.
      expect(all.first.applicability, ContractClauseApplicability.casamento);
      expect(all.first.summary, 'Resumo da contratação.');
      expect(all.last.applicability, ContractClauseApplicability.todos);
      expect(all.last.summary, isNull);
      final active = await libraryRepository.listActive();
      expect(active.map((item) => item.id), ['lib-1']);

      await clauseRepository.insert(
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          sourceLibraryId: 'lib-1',
          position: 1,
          title: 'DA CONTRATAÇÃO',
          content: 'Cópia para o contrato.',
          editedFromLibrary: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final clauses = await clauseRepository.listByContractId('ctr-1');
      expect(clauses, hasLength(1));
      expect(clauses.first.sourceLibraryId, 'lib-1');
      expect(clauses.first.content, 'Cópia para o contrato.');
    });

    test('replaceOrder persists the final clause order', () async {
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

      final stored = await clauseRepository.listByContractId('ctr-1');
      final reordered = [stored[2], stored[0], stored[1]]
          .asMap()
          .entries
          .map((entry) => entry.value.copyWith(position: entry.key + 1))
          .toList();

      await clauseRepository.replaceOrder(
        contractId: 'ctr-1',
        clauses: reordered,
      );

      final after = await clauseRepository.listByContractId('ctr-1');
      expect(after.map((clause) => clause.title), [
        'Cláusula 3',
        'Cláusula 1',
        'Cláusula 2',
      ]);
      expect(after.map((clause) => clause.position), [1, 2, 3]);
    });

    test('library edit never changes the clause already copied', () async {
      await libraryRepository.insert(
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'Original',
          content: 'Texto original.',
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await clauseRepository.insert(
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          sourceLibraryId: 'lib-1',
          position: 1,
          title: 'Original',
          content: 'Texto original.',
          editedFromLibrary: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await libraryRepository.update(
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'Alterado',
          content: 'Texto alterado na biblioteca.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final contractClause = await clauseRepository.findById('cl-1');
      expect(contractClause!.title, 'Original');
      expect(contractClause.content, 'Texto original.');
    });

    test('deleting a contract cascades its clauses', () async {
      await clauseRepository.insert(
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'Cláusula',
          content: 'Conteúdo',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await contractRepository.delete('ctr-1');

      final clauses = await clauseRepository.listByContractId('ctr-1');
      expect(clauses, isEmpty);
    });

    test('deleting a library item keeps the copied contract clause', () async {
      await libraryRepository.insert(
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'Da biblioteca',
          content: 'Texto.',
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await clauseRepository.insert(
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          sourceLibraryId: 'lib-1',
          position: 1,
          title: 'Da biblioteca',
          content: 'Texto.',
          editedFromLibrary: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await libraryRepository.delete('lib-1');

      final clause = await clauseRepository.findById('cl-1');
      expect(clause, isNotNull);
      expect(clause!.content, 'Texto.');
    });

    test(
      'library items persist across an app restart (close + reopen)',
      () async {
        await libraryRepository.insert(
          ContractClauseLibraryItem(
            id: 'lib-restart',
            title: 'FORO',
            content: 'Foro competente.',
            summary: 'Foro de eleição.',
            applicability: ContractClauseApplicability.corporativo,
            position: 0,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await database.close();

        final reopened = AppDatabase.forTesting(dbFile);
        addTearDown(reopened.close);

        final reloaded = DriftContractClauseLibraryRepository(
          reopened,
        ).listAll();
        final items = await reloaded;
        expect(items, hasLength(1));
        expect(items.first.id, 'lib-restart');
        expect(items.first.title, 'FORO');
        expect(items.first.summary, 'Foro de eleição.');
        expect(
          items.first.applicability,
          ContractClauseApplicability.corporativo,
        );
      },
    );
  });
}
