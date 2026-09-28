import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_clause_library_mapper.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_clause_library_repository.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';

/// Drift-backed persistence for [ContractClauseLibraryItem].
class DriftContractClauseLibraryRepository
    implements ContractClauseLibraryRepository {
  DriftContractClauseLibraryRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<ContractClauseLibraryItem>> listAll() async {
    final rows = await _database.contractClauseLibraryDao.getAllOrdered();
    return rows
        .map(ContractClauseLibraryMapper.toDomain)
        .toList(growable: false);
  }

  @override
  Future<List<ContractClauseLibraryItem>> listActive() async {
    final rows = await _database.contractClauseLibraryDao.getAllActive();
    return rows
        .map(ContractClauseLibraryMapper.toDomain)
        .toList(growable: false);
  }

  @override
  Future<ContractClauseLibraryItem?> findById(String id) async {
    final row = await _database.contractClauseLibraryDao.getById(id);
    if (row == null) return null;
    return ContractClauseLibraryMapper.toDomain(row);
  }

  @override
  Future<int> nextPosition() =>
      _database.contractClauseLibraryDao.nextPosition();

  @override
  Future<void> insert(ContractClauseLibraryItem item) async {
    await _database.contractClauseLibraryDao.insertRow(
      ContractClauseLibraryMapper.toInsertCompanion(item),
    );
  }

  @override
  Future<void> update(ContractClauseLibraryItem item) async {
    final updated = await _database.contractClauseLibraryDao.updateRow(
      ContractClauseLibraryMapper.toUpdateCompanion(item),
    );
    if (!updated) {
      throw StateError(
        'ContractClauseLibraryItem not found for update: ${item.id}',
      );
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.contractClauseLibraryDao.deleteById(id);
    if (!deleted) {
      throw StateError('ContractClauseLibraryItem not found for delete: $id');
    }
  }
}
