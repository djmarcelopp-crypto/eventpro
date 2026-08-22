import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12);

  test('copyWith changes fields and keeps identity', () {
    final clause = ContractClause(
      id: 'cl-1',
      contractId: 'ctr-1',
      sourceLibraryId: 'lib-1',
      position: 2,
      title: 'DA CONTRATAÇÃO',
      content: 'Texto.',
      editedFromLibrary: false,
      createdAt: now,
      updatedAt: now,
    );

    final updated = clause.copyWith(
      title: 'DA CONTRATAÇÃO E DO OBJETO',
      content: 'Texto novo.',
      position: 3,
      editedFromLibrary: true,
      updatedAt: now.add(const Duration(hours: 1)),
    );

    expect(updated.id, 'cl-1');
    expect(updated.contractId, 'ctr-1');
    expect(updated.sourceLibraryId, 'lib-1');
    expect(updated.title, 'DA CONTRATAÇÃO E DO OBJETO');
    expect(updated.content, 'Texto novo.');
    expect(updated.position, 3);
    expect(updated.editedFromLibrary, isTrue);
    expect(updated.createdAt, now);
  });

  test('clearSourceLibraryId removes the library origin', () {
    final clause = ContractClause(
      id: 'cl-1',
      contractId: 'ctr-1',
      sourceLibraryId: 'lib-1',
      position: 1,
      title: 'T',
      content: 'C',
      editedFromLibrary: true,
      createdAt: now,
      updatedAt: now,
    );

    final cleared = clause.copyWith(clearSourceLibraryId: true);

    expect(cleared.sourceLibraryId, isNull);
    expect(cleared.isFromLibrary, isFalse);
  });

  test('isFromLibrary reflects sourceLibraryId', () {
    final fromLibrary = ContractClause(
      id: 'a',
      contractId: 'c',
      sourceLibraryId: 'lib-1',
      position: 1,
      title: 'T',
      content: 'C',
      createdAt: now,
      updatedAt: now,
    );
    final specific = ContractClause(
      id: 'b',
      contractId: 'c',
      position: 1,
      title: 'T',
      content: 'C',
      createdAt: now,
      updatedAt: now,
    );

    expect(fromLibrary.isFromLibrary, isTrue);
    expect(specific.isFromLibrary, isFalse);
  });

  test('equality is value based', () {
    final a = ContractClause(
      id: 'cl-1',
      contractId: 'ctr-1',
      position: 1,
      title: 'T',
      content: 'C',
      createdAt: now,
      updatedAt: now,
    );
    final b = ContractClause(
      id: 'cl-1',
      contractId: 'ctr-1',
      position: 1,
      title: 'T',
      content: 'C',
      createdAt: now,
      updatedAt: now,
    );

    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));
  });
}
