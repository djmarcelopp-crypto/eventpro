import 'operational_lot.dart';

/// Outcome of `OperationalLotService.createFromQuote`.
enum OperationalLotCreationStatus {
  success,
  validationFailed,
  quoteNotFound,
  duplicateActiveLot,
  failure,
}

/// Result of creating an [OperationalLot] from a quote.
class OperationalLotCreationResult {
  const OperationalLotCreationResult._({
    required this.status,
    this.lot,
    this.errors = const [],
  });

  factory OperationalLotCreationResult.success(OperationalLot lot) {
    return OperationalLotCreationResult._(
      status: OperationalLotCreationStatus.success,
      lot: lot,
    );
  }

  factory OperationalLotCreationResult.validationFailed(List<String> errors) {
    return OperationalLotCreationResult._(
      status: OperationalLotCreationStatus.validationFailed,
      errors: errors,
    );
  }

  factory OperationalLotCreationResult.quoteNotFound() {
    return const OperationalLotCreationResult._(
      status: OperationalLotCreationStatus.quoteNotFound,
    );
  }

  factory OperationalLotCreationResult.duplicateActiveLot() {
    return const OperationalLotCreationResult._(
      status: OperationalLotCreationStatus.duplicateActiveLot,
    );
  }

  factory OperationalLotCreationResult.failure() {
    return const OperationalLotCreationResult._(
      status: OperationalLotCreationStatus.failure,
    );
  }

  final OperationalLotCreationStatus status;
  final OperationalLot? lot;
  final List<String> errors;

  bool get isSuccess => status == OperationalLotCreationStatus.success;
}
