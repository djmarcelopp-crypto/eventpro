part of '../app_database.dart';

@DriftAccessor(tables: [ContractClauseLibrary])
class ContractClauseLibraryDao extends DatabaseAccessor<AppDatabase>
    with _$ContractClauseLibraryDaoMixin {
  ContractClauseLibraryDao(super.db);

  Future<List<ContractClauseLibraryRow>> getAllOrdered() {
    return (select(contractClauseLibrary)
          ..orderBy([
            (row) => OrderingTerm.asc(row.position),
            (row) => OrderingTerm.desc(row.updatedAt),
          ]))
        .get();
  }

  Future<List<ContractClauseLibraryRow>> getAllActive() {
    return (select(contractClauseLibrary)
          ..where((row) => row.active.equals(true))
          ..orderBy([(row) => OrderingTerm.asc(row.position)]))
        .get();
  }

  Future<ContractClauseLibraryRow?> getById(String id) {
    return (select(
      contractClauseLibrary,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<int> nextPosition() async {
    final aggregate = await (select(contractClauseLibrary)
          ..orderBy([(row) => OrderingTerm.desc(row.position)]))
        .get();
    final maxPosition = aggregate.isEmpty
        ? -1
        : aggregate.map((row) => row.position).reduce((a, b) => a > b ? a : b);
    return maxPosition + 1;
  }

  Future<void> insertRow(ContractClauseLibraryCompanion row) {
    return into(contractClauseLibrary).insert(row);
  }

  Future<bool> updateRow(ContractClauseLibraryCompanion row) {
    return update(contractClauseLibrary).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      contractClauseLibrary,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
