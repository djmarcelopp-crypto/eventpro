import 'contract_clause_library_item.dart';

enum ContractClauseLibraryOperationStatus {
  success,
  validationFailed,
  notFound,
  deleted,
  failure,
}

class ContractClauseLibraryOperationResult {
  const ContractClauseLibraryOperationResult._({
    required this.status,
    this.item,
    this.errors = const [],
  });

  factory ContractClauseLibraryOperationResult.success(
    ContractClauseLibraryItem item,
  ) {
    return ContractClauseLibraryOperationResult._(
      status: ContractClauseLibraryOperationStatus.success,
      item: item,
    );
  }

  factory ContractClauseLibraryOperationResult.validationFailed(
    List<String> errors,
  ) {
    return ContractClauseLibraryOperationResult._(
      status: ContractClauseLibraryOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory ContractClauseLibraryOperationResult.notFound() {
    return const ContractClauseLibraryOperationResult._(
      status: ContractClauseLibraryOperationStatus.notFound,
    );
  }

  factory ContractClauseLibraryOperationResult.deleted(
    ContractClauseLibraryItem item,
  ) {
    return ContractClauseLibraryOperationResult._(
      status: ContractClauseLibraryOperationStatus.deleted,
      item: item,
    );
  }

  factory ContractClauseLibraryOperationResult.failure() {
    return const ContractClauseLibraryOperationResult._(
      status: ContractClauseLibraryOperationStatus.failure,
    );
  }

  final ContractClauseLibraryOperationStatus status;
  final ContractClauseLibraryItem? item;
  final List<String> errors;

  bool get isSuccess => status == ContractClauseLibraryOperationStatus.success;
  bool get isDeleted => status == ContractClauseLibraryOperationStatus.deleted;
}
