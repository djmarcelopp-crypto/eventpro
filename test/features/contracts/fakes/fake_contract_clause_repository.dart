import 'package:eventpro/features/contracts/data/repositories/contract_clause_repository.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';

class FakeContractClauseRepository implements ContractClauseRepository {
  FakeContractClauseRepository({List<ContractClause>? initialClauses})
    : _clauses = List<ContractClause>.from(initialClauses ?? const []);

  final List<ContractClause> _clauses;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<ContractClause>> listByContractId(String contractId) async {
    _failIfRequested();
    final matches = _clauses
        .where((clause) => clause.contractId == contractId)
        .toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return List<ContractClause>.unmodifiable(matches);
  }

  @override
  Future<ContractClause?> findById(String id) async {
    _failIfRequested();
    for (final clause in _clauses) {
      if (clause.id == id) return clause;
    }
    return null;
  }

  @override
  Future<void> insert(ContractClause clause) async {
    _failIfRequested();
    _clauses.add(clause);
  }

  @override
  Future<void> update(ContractClause clause) async {
    _failIfRequested();
    final index = _clauses.indexWhere((current) => current.id == clause.id);
    if (index == -1) {
      throw StateError('Clause not found for update: ${clause.id}');
    }
    _clauses[index] = clause;
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _clauses.length;
    _clauses.removeWhere((clause) => clause.id == id);
    if (_clauses.length == lengthBefore) {
      throw StateError('Clause not found for delete: $id');
    }
  }

  @override
  Future<void> replaceOrder({
    required String contractId,
    required List<ContractClause> clauses,
  }) async {
    _failIfRequested();
    _clauses.removeWhere((clause) => clause.contractId == contractId);
    _clauses.addAll(clauses);
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) return;
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
