import 'lot_checklist_item.dart';

/// Outcome of [LotChecklistService] operations.
enum LotChecklistOperationStatus {
  success,
  validationFailed,
  notFound,
  lotNotFound,
  lotClosed,
  failure,
}

/// Result of marking a [LotChecklistItem] done/undone.
class LotChecklistOperationResult {
  const LotChecklistOperationResult._({
    required this.status,
    this.item,
    this.errors = const [],
    this.message,
  });

  static const lotClosedError =
      'Lote finalizado ou cancelado não aceita alterações no checklist';

  factory LotChecklistOperationResult.success(LotChecklistItem item) {
    return LotChecklistOperationResult._(
      status: LotChecklistOperationStatus.success,
      item: item,
    );
  }

  factory LotChecklistOperationResult.validationFailed(List<String> errors) {
    return LotChecklistOperationResult._(
      status: LotChecklistOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory LotChecklistOperationResult.notFound() {
    return const LotChecklistOperationResult._(
      status: LotChecklistOperationStatus.notFound,
    );
  }

  factory LotChecklistOperationResult.lotNotFound() {
    return const LotChecklistOperationResult._(
      status: LotChecklistOperationStatus.lotNotFound,
    );
  }

  factory LotChecklistOperationResult.lotClosed() {
    return const LotChecklistOperationResult._(
      status: LotChecklistOperationStatus.lotClosed,
      message: lotClosedError,
    );
  }

  factory LotChecklistOperationResult.failure() {
    return const LotChecklistOperationResult._(
      status: LotChecklistOperationStatus.failure,
    );
  }

  final LotChecklistOperationStatus status;
  final LotChecklistItem? item;
  final List<String> errors;
  final String? message;

  bool get isSuccess => status == LotChecklistOperationStatus.success;
}
