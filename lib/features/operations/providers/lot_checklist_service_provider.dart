import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/lot_checklist_service.dart';
import 'lot_checklist_item_repository_provider.dart';
import 'operational_lot_repository_provider.dart';
import 'operations_clock_provider.dart';

/// Composes [LotChecklistService] with the repository contracts it needs.
/// Follows the `*ServiceProvider` composition pattern (Service → Repository →
/// DAO → Drift; no direct DB access from providers/UI).
final lotChecklistServiceProvider = Provider<LotChecklistService>((ref) {
  return LotChecklistService(
    itemRepository: ref.watch(lotChecklistItemRepositoryProvider),
    lotRepository: ref.watch(operationalLotRepositoryProvider),
    clock: ref.watch(operationsClockProvider),
  );
});
