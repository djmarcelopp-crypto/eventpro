import 'lot_checkpoint.dart';

/// Outcome of `LotCheckpointService.register`.
enum LotCheckpointOperationStatus {
  success,
  validationFailed,
  notFound,
  lotClosed,
  invalidTransition,
  failure,
}

/// Result of registering an operational checkpoint on an
/// [OperationalLot].
class LotCheckpointOperationResult {
  const LotCheckpointOperationResult._({
    required this.status,
    this.checkpoint,
    this.errors = const [],
    this.message,
  });

  static const lotClosedError =
      'Lote finalizado ou cancelado não aceita checkpoints';
  static const invalidTransitionError =
      'Etapa logística fora de ordem para este lote';

  factory LotCheckpointOperationResult.success(LotCheckpoint checkpoint) {
    return LotCheckpointOperationResult._(
      status: LotCheckpointOperationStatus.success,
      checkpoint: checkpoint,
    );
  }

  factory LotCheckpointOperationResult.validationFailed(List<String> errors) {
    return LotCheckpointOperationResult._(
      status: LotCheckpointOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory LotCheckpointOperationResult.notFound() {
    return const LotCheckpointOperationResult._(
      status: LotCheckpointOperationStatus.notFound,
    );
  }

  factory LotCheckpointOperationResult.lotClosed() {
    return const LotCheckpointOperationResult._(
      status: LotCheckpointOperationStatus.lotClosed,
      message: lotClosedError,
    );
  }

  factory LotCheckpointOperationResult.invalidTransition() {
    return const LotCheckpointOperationResult._(
      status: LotCheckpointOperationStatus.invalidTransition,
      message: invalidTransitionError,
    );
  }

  factory LotCheckpointOperationResult.failure() {
    return const LotCheckpointOperationResult._(
      status: LotCheckpointOperationStatus.failure,
    );
  }

  final LotCheckpointOperationStatus status;
  final LotCheckpoint? checkpoint;
  final List<String> errors;
  final String? message;

  bool get isSuccess => status == LotCheckpointOperationStatus.success;
}
