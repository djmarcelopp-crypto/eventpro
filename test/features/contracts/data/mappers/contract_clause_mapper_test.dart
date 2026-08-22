import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_clause_library_mapper.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_clause_mapper.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12, 30, 15);

  group('ContractClauseMapper', () {
    test('toDomain maps every field', () {
      final row = ContractClauseRow(
        id: 'cl-1',
        contractId: 'ctr-1',
        sourceLibraryId: 'lib-1',
        position: 2,
        title: 'DA CONTRATAÇÃO',
        content: 'Texto da cláusula.',
        editedFromLibrary: true,
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
      );

      final clause = ContractClauseMapper.toDomain(row);

      expect(clause.id, 'cl-1');
      expect(clause.contractId, 'ctr-1');
      expect(clause.sourceLibraryId, 'lib-1');
      expect(clause.position, 2);
      expect(clause.title, 'DA CONTRATAÇÃO');
      expect(clause.content, 'Texto da cláusula.');
      expect(clause.editedFromLibrary, isTrue);
      expect(clause.createdAt, now);
      expect(clause.updatedAt, now);
    });

    test('toInsertCompanion round-trips through the row', () {
      final clause = ContractClause(
        id: 'cl-1',
        contractId: 'ctr-1',
        sourceLibraryId: 'lib-1',
        position: 2,
        title: 'DA CONTRATAÇÃO',
        content: 'Texto da cláusula.',
        editedFromLibrary: true,
        createdAt: now,
        updatedAt: now,
      );

      final companion = ContractClauseMapper.toInsertCompanion(clause);

      expect(companion.id.value, 'cl-1');
      expect(companion.contractId.value, 'ctr-1');
      expect(companion.sourceLibraryId.value, 'lib-1');
      expect(companion.position.value, 2);
      expect(companion.title.value, 'DA CONTRATAÇÃO');
      expect(companion.content.value, 'Texto da cláusula.');
      expect(companion.editedFromLibrary.value, isTrue);
      expect(companion.createdAt.value, now.millisecondsSinceEpoch);
      expect(companion.updatedAt.value, now.millisecondsSinceEpoch);
    });
  });

  group('ContractClauseLibraryMapper', () {
    test('toDomain maps every field', () {
      final row = ContractClauseLibraryRow(
        id: 'lib-1',
        title: 'DA CONTRATAÇÃO',
        content: 'Texto.',
        summary: 'Resumo curto.',
        applicability: 'casamento',
        active: true,
        position: 3,
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
      );

      final item = ContractClauseLibraryMapper.toDomain(row);

      expect(item.id, 'lib-1');
      expect(item.title, 'DA CONTRATAÇÃO');
      expect(item.content, 'Texto.');
      expect(item.summary, 'Resumo curto.');
      expect(item.applicability, ContractClauseApplicability.casamento);
      expect(item.active, isTrue);
      expect(item.position, 3);
      expect(item.createdAt, now);
      expect(item.updatedAt, now);
    });

    test('toInsertCompanion round-trips through the row', () {
      final item = ContractClauseLibraryItem(
        id: 'lib-1',
        title: 'DA CONTRATAÇÃO',
        content: 'Texto.',
        summary: 'Resumo curto.',
        applicability: ContractClauseApplicability.show,
        active: false,
        position: 3,
        createdAt: now,
        updatedAt: now,
      );

      final companion = ContractClauseLibraryMapper.toInsertCompanion(item);

      expect(companion.id.value, 'lib-1');
      expect(companion.title.value, 'DA CONTRATAÇÃO');
      expect(companion.content.value, 'Texto.');
      expect(companion.summary.value, 'Resumo curto.');
      expect(companion.applicability.value, 'show');
      expect(companion.active.value, isFalse);
      expect(companion.position.value, 3);
      expect(companion.createdAt.value, now.millisecondsSinceEpoch);
      expect(companion.updatedAt.value, now.millisecondsSinceEpoch);
    });

    test('toDomain defaults unknown applicability to todos', () {
      final row = ContractClauseLibraryRow(
        id: 'lib-1',
        title: 'DA CONTRATAÇÃO',
        content: 'Texto.',
        applicability: 'valor-desconhecido',
        active: true,
        position: 3,
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
      );

      final item = ContractClauseLibraryMapper.toDomain(row);
      expect(item.applicability, ContractClauseApplicability.todos);
    });
  });
}
