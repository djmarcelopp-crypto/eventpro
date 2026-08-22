part of '../app_database.dart';

@DriftAccessor(tables: [ContractClauses])
class ContractClausesDao extends DatabaseAccessor<AppDatabase>
    with _$ContractClausesDaoMixin {
  ContractClausesDao(super.db);

  Future<List<ContractClauseRow>> getByContractId(String contractId) {
    return (select(contractClauses)
          ..where((row) => row.contractId.equals(contractId))
          ..orderBy([(row) => OrderingTerm.asc(row.position)]))
        .get();
  }

  Future<ContractClauseRow?> getById(String id) {
    return (select(
      contractClauses,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<int> nextPosition(String contractId) async {
    final rows = await getByContractId(contractId);
    final maxPosition = rows.isEmpty
        ? 0
        : rows.map((row) => row.position).reduce((a, b) => a > b ? a : b);
    return maxPosition + 1;
  }

  Future<void> insertRow(ContractClausesCompanion row) {
    return into(contractClauses).insert(row);
  }

  Future<bool> updateRow(ContractClausesCompanion row) {
    return update(contractClauses).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      contractClauses,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
