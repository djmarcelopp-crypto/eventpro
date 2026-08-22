import 'package:eventpro/features/operations/data/repositories/lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item_operation_result.dart';
import 'package:eventpro/features/operations/utils/lot_equipment_item_validator.dart';

/// Records operational quantities on a [LotEquipmentItem].
///
/// Each operation SETS the quantity for its field and re-validates the whole
/// line against [LotEquipmentItemValidator], so the ordering invariants
/// (`separated <= planned`, `checked <= separated`, `departure <= checked`,
/// `return <= departure`) are always enforced without duplicating rules here.
///
/// Finalized/cancelled lots reject any change. Persistence goes through
/// [LotEquipmentItemRepository] — no Drift access from this layer.
class LotEquipmentItemService {
  LotEquipmentItemService({
    required LotEquipmentItemRepository itemRepository,
    required OperationalLotRepository lotRepository,
    DateTime Function()? clock,
  })  : _itemRepository = itemRepository,
        _lotRepository = lotRepository,
        _clock = clock ?? DateTime.now;

  final LotEquipmentItemRepository _itemRepository;
  final OperationalLotRepository _lotRepository;
  final DateTime Function() _clock;

  /// Records the separated quantity.
  Future<LotEquipmentItemOperationResult> recordSeparation({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _record(
      itemId: itemId,
      quantity: quantity,
      now: now,
      apply: (item, at) =>
          item.copyWith(separatedQuantity: quantity, updatedAt: at),
    );
  }

  /// Records the checked (conferida) quantity.
  Future<LotEquipmentItemOperationResult> recordCheck({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _record(
      itemId: itemId,
      quantity: quantity,
      now: now,
      apply: (item, at) =>
          item.copyWith(checkedQuantity: quantity, updatedAt: at),
    );
  }

  /// Records the departed quantity.
  Future<LotEquipmentItemOperationResult> recordDeparture({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _record(
      itemId: itemId,
      quantity: quantity,
      now: now,
      apply: (item, at) =>
          item.copyWith(departureQuantity: quantity, updatedAt: at),
    );
  }

  /// Records the returned quantity.
  Future<LotEquipmentItemOperationResult> recordReturn({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _record(
      itemId: itemId,
      quantity: quantity,
      now: now,
      apply: (item, at) =>
          item.copyWith(returnQuantity: quantity, updatedAt: at),
    );
  }

  Future<LotEquipmentItemOperationResult> _record({
    required String itemId,
    required int quantity,
    required DateTime? now,
    required LotEquipmentItem Function(LotEquipmentItem item, DateTime at)
        apply,
  }) async {
    final item = await _itemRepository.findById(itemId);
    if (item == null) {
      return LotEquipmentItemOperationResult.notFound();
    }

    final lot = await _lotRepository.findById(item.lotId);
    if (lot == null) {
      return LotEquipmentItemOperationResult.lotNotFound();
    }
    if (!lot.isOperable) {
      return LotEquipmentItemOperationResult.lotClosed();
    }

    final at = now ?? _clock();
    final updated = apply(item, at);

    final validation = LotEquipmentItemValidator.validate(updated);
    if (!validation.isValid) {
      return LotEquipmentItemOperationResult.validationFailed(
        validation.errors,
      );
    }

    try {
      await _itemRepository.update(updated);
      return LotEquipmentItemOperationResult.success(updated);
    } catch (_) {
      return LotEquipmentItemOperationResult.failure();
    }
  }
}
