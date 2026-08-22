import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/lot_equipment_item_service.dart';
import 'lot_equipment_item_repository_provider.dart';
import 'operational_lot_repository_provider.dart';
import 'operations_clock_provider.dart';

/// Composes [LotEquipmentItemService] with the repository contracts it needs.
/// Follows the `*ServiceProvider` composition pattern (Service → Repository →
/// DAO → Drift; no direct DB access from providers/UI).
final lotEquipmentItemServiceProvider = Provider<LotEquipmentItemService>((
  ref,
) {
  return LotEquipmentItemService(
    itemRepository: ref.watch(lotEquipmentItemRepositoryProvider),
    lotRepository: ref.watch(operationalLotRepositoryProvider),
    clock: ref.watch(operationsClockProvider),
  );
});
