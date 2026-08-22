import 'package:eventpro/features/operations/data/repositories/lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_checklist_operation_result.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_item_validator.dart';

/// Marks [LotChecklistItem] items done/undone on an [OperationalLot].
///
/// Reuses [LotChecklistItemValidator] (done requires `completedAt`), preserves
/// ordering and existing data, and blocks changes on finalized/cancelled lots.
/// Persistence goes through [LotChecklistItemRepository] — no Drift access.
class LotChecklistService {
  LotChecklistService({
    required LotChecklistItemRepository itemRepository,
    required OperationalLotRepository lotRepository,
    DateTime Function()? clock,
  })  : _itemRepository = itemRepository,
        _lotRepository = lotRepository,
        _clock = clock ?? DateTime.now;

  final LotChecklistItemRepository _itemRepository;
  final OperationalLotRepository _lotRepository;
  final DateTime Function() _clock;

  /// Marks an item as done. [completedAt] defaults to the clock when omitted.
  Future<LotChecklistOperationResult> markDone({
    required String itemId,
    DateTime? completedAt,
  }) async {
    return _apply(
      itemId: itemId,
      build: (item) => item.markDone(completedAt ?? _clock()),
    );
  }

  /// Reverts an item to not-done, clearing its [LotChecklistItem.completedAt].
  Future<LotChecklistOperationResult> markUndone({
    required String itemId,
  }) async {
    return _apply(itemId: itemId, build: (item) => item.markUndone());
  }

  Future<LotChecklistOperationResult> _apply({
    required String itemId,
    required LotChecklistItem Function(LotChecklistItem item) build,
  }) async {
    final item = await _itemRepository.findById(itemId);
    if (item == null) {
      return LotChecklistOperationResult.notFound();
    }

    final lot = await _lotRepository.findById(item.lotId);
    if (lot == null) {
      return LotChecklistOperationResult.lotNotFound();
    }
    if (!lot.isOperable) {
      return LotChecklistOperationResult.lotClosed();
    }

    final updated = build(item);

    final validation = LotChecklistItemValidator.validate(updated);
    if (!validation.isValid) {
      return LotChecklistOperationResult.validationFailed(validation.errors);
    }

    try {
      await _itemRepository.update(updated);
      return LotChecklistOperationResult.success(updated);
    } catch (_) {
      return LotChecklistOperationResult.failure();
    }
  }
}
