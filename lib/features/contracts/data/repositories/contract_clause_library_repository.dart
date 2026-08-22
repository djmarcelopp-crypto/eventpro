import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';

/// Domain contract for persisting [ContractClauseLibraryItem] records.
///
/// Storage-agnostic: no Drift implementation here.
abstract class ContractClauseLibraryRepository {
  Future<List<ContractClauseLibraryItem>> listAll();

  Future<List<ContractClauseLibraryItem>> listActive();

  Future<ContractClauseLibraryItem?> findById(String id);

  Future<int> nextPosition();

  Future<void> insert(ContractClauseLibraryItem item);

  Future<void> update(ContractClauseLibraryItem item);

  Future<void> delete(String id);
}
