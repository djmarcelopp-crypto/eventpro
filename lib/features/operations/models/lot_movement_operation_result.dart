import 'lot_movement.dart';

/// Outcome of `LotMovementService.register`.
enum LotMovementOperationStatus {
  success,
  validationFailed,
  notFound,
  lotClosed,
  failure,
}

/// Result of registering a departure/return movement on an
/// [OperationalLot].
class LotMovementOperationResult {
  const LotMovementOperationResult._({
    required this.status,
    this.movement,
    this.errors = const [],
    this.message,
  });

  static const lotClosedError =
      'Lote finalizado ou cancelado não aceita movimentos';

  factory LotMovementOperationResult.success(LotMovement movement) {
    return LotMovementOperationResult._(
      status: LotMovementOperationStatus.success,
      movement: movement,
    );
  }

  factory LotMovementOperationResult.validationFailed(List<String> errors) {
    return LotMovementOperationResult._(
      status: LotMovementOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory LotMovementOperationResult.notFound() {
    return const LotMovementOperationResult._(
      status: LotMovementOperationStatus.notFound,
    );
  }

  factory LotMovementOperationResult.lotClosed() {
    return const LotMovementOperationResult._(
      status: LotMovementOperationStatus.lotClosed,
      message: lotClosedError,
    );
  }

  factory LotMovementOperationResult.failure() {
    return const LotMovementOperationResult._(
      status: LotMovementOperationStatus.failure,
    );
  }

  final LotMovementOperationStatus status;
  final LotMovement? movement;
  final List<String> errors;
  final String? message;

  bool get isSuccess => status == LotMovementOperationStatus.success;
}
