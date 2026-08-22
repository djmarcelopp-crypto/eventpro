import 'lot_equipment_item.dart';

/// Outcome of [LotEquipmentItemService] quantity operations.
enum LotEquipmentItemOperationStatus {
  success,
  validationFailed,
  notFound,
  lotNotFound,
  lotClosed,
  failure,
}

/// Result of recording a quantity operation (separation/check/departure/
/// return) on a [LotEquipmentItem].
class LotEquipmentItemOperationResult {
  const LotEquipmentItemOperationResult._({
    required this.status,
    this.item,
    this.errors = const [],
    this.message,
  });

  static const lotClosedError =
      'Lote finalizado ou cancelado não aceita alterações de quantidade';

  factory LotEquipmentItemOperationResult.success(LotEquipmentItem item) {
    return LotEquipmentItemOperationResult._(
      status: LotEquipmentItemOperationStatus.success,
      item: item,
    );
  }

  factory LotEquipmentItemOperationResult.validationFailed(
    List<String> errors,
  ) {
    return LotEquipmentItemOperationResult._(
      status: LotEquipmentItemOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory LotEquipmentItemOperationResult.notFound() {
    return const LotEquipmentItemOperationResult._(
      status: LotEquipmentItemOperationStatus.notFound,
    );
  }

  factory LotEquipmentItemOperationResult.lotNotFound() {
    return const LotEquipmentItemOperationResult._(
      status: LotEquipmentItemOperationStatus.lotNotFound,
    );
  }

  factory LotEquipmentItemOperationResult.lotClosed() {
    return const LotEquipmentItemOperationResult._(
      status: LotEquipmentItemOperationStatus.lotClosed,
      message: lotClosedError,
    );
  }

  factory LotEquipmentItemOperationResult.failure() {
    return const LotEquipmentItemOperationResult._(
      status: LotEquipmentItemOperationStatus.failure,
    );
  }

  final LotEquipmentItemOperationStatus status;
  final LotEquipmentItem? item;
  final List<String> errors;
  final String? message;

  bool get isSuccess => status == LotEquipmentItemOperationStatus.success;
}
