import 'contract_clause.dart';

enum ContractClauseOperationStatus {
  success,
  validationFailed,
  notFound,
  contractNotFound,
  contractFrozen,
  contractNotEditable,
  libraryItemNotFound,
  libraryItemInactive,
  failure,
}

class ContractClauseOperationResult {
  const ContractClauseOperationResult._({
    required this.status,
    this.clause,
    this.clauses = const [],
    this.errors = const [],
  });

  factory ContractClauseOperationResult.success(ContractClause clause) {
    return ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.success,
      clause: clause,
    );
  }

  factory ContractClauseOperationResult.successAll(
    List<ContractClause> clauses,
  ) {
    return ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.success,
      clauses: clauses,
    );
  }

  factory ContractClauseOperationResult.validationFailed(
    List<String> errors,
  ) {
    return ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory ContractClauseOperationResult.notFound() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.notFound,
    );
  }

  factory ContractClauseOperationResult.contractNotFound() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.contractNotFound,
    );
  }

  factory ContractClauseOperationResult.contractFrozen() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.contractFrozen,
    );
  }

  factory ContractClauseOperationResult.contractNotEditable() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.contractNotEditable,
    );
  }

  factory ContractClauseOperationResult.libraryItemNotFound() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.libraryItemNotFound,
    );
  }

  factory ContractClauseOperationResult.libraryItemInactive() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.libraryItemInactive,
    );
  }

  factory ContractClauseOperationResult.failure() {
    return const ContractClauseOperationResult._(
      status: ContractClauseOperationStatus.failure,
    );
  }

  final ContractClauseOperationStatus status;
  final ContractClause? clause;
  final List<ContractClause> clauses;
  final List<String> errors;

  bool get isSuccess => status == ContractClauseOperationStatus.success;
}
