import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_clause_mapper.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_clause_repository.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';

/// Drift-backed persistence for [ContractClause].
class DriftContractClauseRepository implements ContractClauseRepository {
  DriftContractClauseRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<ContractClause>> listByContractId(String contractId) async {
    final rows = await _database.contractClausesDao.getByContractId(contractId);
    return rows.map(ContractClauseMapper.toDomain).toList(growable: false);
  }

  @override
  Future<ContractClause?> findById(String id) async {
    final row = await _database.contractClausesDao.getById(id);
    if (row == null) return null;
    return ContractClauseMapper.toDomain(row);
  }

  @override
  Future<void> insert(ContractClause clause) async {
    await _database.contractClausesDao.insertRow(
      ContractClauseMapper.toInsertCompanion(clause),
    );
  }

  @override
  Future<void> update(ContractClause clause) async {
    final updated = await _database.contractClausesDao.updateRow(
      ContractClauseMapper.toUpdateCompanion(clause),
    );
    if (!updated) {
      throw StateError('ContractClause not found for update: ${clause.id}');
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.contractClausesDao.deleteById(id);
    if (!deleted) {
      throw StateError('ContractClause not found for delete: $id');
    }
  }

  @override
  Future<void> replaceOrder({
    required String contractId,
    required List<ContractClause> clauses,
  }) async {
    await _database.transaction(() async {
      for (var index = 0; index < clauses.length; index++) {
        final clause = clauses[index];
        await _database.contractClausesDao.updateRow(
          ContractClauseMapper.toUpdateCompanion(
            clause.copyWith(position: index + 1),
          ),
        );
      }
    });
  }
}
