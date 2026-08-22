import 'package:eventpro/features/contracts/models/contract_clause.dart';

/// Domain contract for persisting [ContractClause] records.
///
/// Storage-agnostic: no Drift implementation here.
abstract class ContractClauseRepository {
  Future<List<ContractClause>> listByContractId(String contractId);

  Future<ContractClause?> findById(String id);

  Future<void> insert(ContractClause clause);

  Future<void> update(ContractClause clause);

  Future<void> delete(String id);

  /// Persists a reordering: the list reflects the final desired order.
  Future<void> replaceOrder({
    required String contractId,
    required List<ContractClause> clauses,
  });
}
