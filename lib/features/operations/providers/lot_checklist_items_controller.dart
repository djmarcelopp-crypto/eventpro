import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lot_checklist_item.dart';
import '../models/lot_checklist_operation_result.dart';
import '../utils/lot_checklist_service.dart';
import 'lot_checklist_item_repository_provider.dart';
import 'lot_checklist_service_provider.dart';

/// Checklist items of a lot with interactive mark-done/mark-undone.
///
/// Mutations always go through [LotChecklistService] (domain rules live
/// there, never in the UI); on success the updated item replaces its
/// previous entry in the local state so the section and progress refresh.
class LotChecklistItemsNotifier extends AsyncNotifier<List<LotChecklistItem>> {
  LotChecklistItemsNotifier(this.lotId);

  final String lotId;

  @override
  Future<List<LotChecklistItem>> build() async {
    return ref.read(lotChecklistItemRepositoryProvider).listByLotId(lotId);
  }

  LotChecklistService get _service => ref.read(lotChecklistServiceProvider);

  Future<LotChecklistOperationResult> markDone({
    required String itemId,
    DateTime? completedAt,
  }) async {
    final result = await _service.markDone(
      itemId: itemId,
      completedAt: completedAt,
    );
    _apply(result);
    return result;
  }

  Future<LotChecklistOperationResult> markUndone({
    required String itemId,
  }) async {
    final result = await _service.markUndone(itemId: itemId);
    _apply(result);
    return result;
  }

  void _apply(LotChecklistOperationResult result) {
    final updated = result.item;
    if (!result.isSuccess || updated == null) {
      return;
    }
    final current = state.value ?? const <LotChecklistItem>[];
    state = AsyncValue.data(
      List<LotChecklistItem>.unmodifiable([
        for (final item in current)
          if (item.id == updated.id) updated else item,
      ]),
    );
  }
}

/// Interactive checklist items of a lot (replaces the read-only
/// `FutureProvider` so the UI can mark items done/undone).
final lotChecklistItemsProvider =
    AsyncNotifierProvider.family<
      LotChecklistItemsNotifier,
      List<LotChecklistItem>,
      String
    >(LotChecklistItemsNotifier.new);
