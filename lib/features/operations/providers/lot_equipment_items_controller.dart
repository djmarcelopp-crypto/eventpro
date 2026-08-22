import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lot_equipment_item.dart';
import '../models/lot_equipment_item_operation_result.dart';
import '../utils/lot_equipment_item_service.dart';
import 'lot_equipment_item_repository_provider.dart';
import 'lot_equipment_item_service_provider.dart';

/// Equipment lines of a lot with interactive quantity operations.
///
/// Mutations always go through [LotEquipmentItemService] (the domain rules
/// live there, never in the UI); on success the updated line replaces its
/// previous entry in the local state so the section and progress refresh
/// without a full reload.
class LotEquipmentItemsNotifier
    extends AsyncNotifier<List<LotEquipmentItem>> {
  LotEquipmentItemsNotifier(this.lotId);

  final String lotId;

  @override
  Future<List<LotEquipmentItem>> build() async {
    return ref.read(lotEquipmentItemRepositoryProvider).listByLotId(lotId);
  }

  LotEquipmentItemService get _service =>
      ref.read(lotEquipmentItemServiceProvider);

  Future<LotEquipmentItemOperationResult> recordSeparation({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _run(
      (service) => service.recordSeparation(
        itemId: itemId,
        quantity: quantity,
        now: now,
      ),
    );
  }

  Future<LotEquipmentItemOperationResult> recordCheck({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _run(
      (service) => service.recordCheck(
        itemId: itemId,
        quantity: quantity,
        now: now,
      ),
    );
  }

  Future<LotEquipmentItemOperationResult> recordDeparture({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _run(
      (service) => service.recordDeparture(
        itemId: itemId,
        quantity: quantity,
        now: now,
      ),
    );
  }

  Future<LotEquipmentItemOperationResult> recordReturn({
    required String itemId,
    required int quantity,
    DateTime? now,
  }) {
    return _run(
      (service) => service.recordReturn(
        itemId: itemId,
        quantity: quantity,
        now: now,
      ),
    );
  }

  Future<LotEquipmentItemOperationResult> _run(
    Future<LotEquipmentItemOperationResult> Function(
      LotEquipmentItemService service,
    )
    operation,
  ) async {
    final result = await operation(_service);
    final updated = result.item;
    if (result.isSuccess && updated != null) {
      final current = state.value ?? const <LotEquipmentItem>[];
      state = AsyncValue.data(
        List<LotEquipmentItem>.unmodifiable([
          for (final item in current)
            if (item.id == updated.id) updated else item,
        ]),
      );
    }
    return result;
  }
}

/// Interactive equipment lines of a lot (replaces the read-only
/// `FutureProvider` so the UI can record separation/check/departure/return).
final lotEquipmentItemsProvider =
    AsyncNotifierProvider.family<LotEquipmentItemsNotifier, List<LotEquipmentItem>, String>(
      LotEquipmentItemsNotifier.new,
    );
