import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12);

  test('copyWith changes fields', () {
    final item = ContractClauseLibraryItem(
      id: 'lib-1',
      title: 'DA CONTRATAÇÃO',
      content: 'Texto.',
      active: true,
      position: 2,
      createdAt: now,
      updatedAt: now,
    );

    final updated = item.copyWith(
      title: 'DO OBJETO',
      content: 'Texto novo.',
      summary: 'Resumo novo.',
      applicability: ContractClauseApplicability.show,
      active: false,
      updatedAt: now.add(const Duration(hours: 1)),
    );

    expect(updated.id, 'lib-1');
    expect(updated.title, 'DO OBJETO');
    expect(updated.content, 'Texto novo.');
    expect(updated.summary, 'Resumo novo.');
    expect(updated.applicability, ContractClauseApplicability.show);
    expect(updated.active, isFalse);
    expect(updated.position, 2);
    expect(updated.createdAt, now);
  });

  test('copyWith clearSummary removes the summary', () {
    final item = ContractClauseLibraryItem(
      id: 'lib-1',
      title: 'T',
      content: 'C',
      summary: 'Resumo',
      position: 1,
      createdAt: now,
      updatedAt: now,
    );

    final cleared = item.copyWith(clearSummary: true);
    expect(cleared.summary, isNull);
  });

  test('defaults: applicability todos and no summary', () {
    final item = ContractClauseLibraryItem(
      id: 'lib-1',
      title: 'T',
      content: 'C',
      position: 1,
      createdAt: now,
      updatedAt: now,
    );

    expect(item.applicability, ContractClauseApplicability.todos);
    expect(item.summary, isNull);
  });

  test('displaySummary falls back to content when summary is empty', () {
    final withSummary = ContractClauseLibraryItem(
      id: 'a',
      title: 'T',
      content: 'Conteúdo completo',
      summary: 'Resumo curto',
      position: 1,
      createdAt: now,
      updatedAt: now,
    );
    expect(withSummary.displaySummary, 'Resumo curto');

    final withoutSummary = ContractClauseLibraryItem(
      id: 'b',
      title: 'T',
      content: 'Conteúdo completo',
      position: 1,
      createdAt: now,
      updatedAt: now,
    );
    expect(withoutSummary.displaySummary, 'Conteúdo completo');
  });

  test('equality is value based', () {
    final a = ContractClauseLibraryItem(
      id: 'lib-1',
      title: 'T',
      content: 'C',
      summary: 'Resumo',
      applicability: ContractClauseApplicability.casamento,
      active: true,
      position: 1,
      createdAt: now,
      updatedAt: now,
    );
    final b = ContractClauseLibraryItem(
      id: 'lib-1',
      title: 'T',
      content: 'C',
      summary: 'Resumo',
      applicability: ContractClauseApplicability.casamento,
      active: true,
      position: 1,
      createdAt: now,
      updatedAt: now,
    );

    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));

    final different = b.copyWith(
      applicability: ContractClauseApplicability.show,
    );
    expect(a, isNot(equals(different)));
  });
}
