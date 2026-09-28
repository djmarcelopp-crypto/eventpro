import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot.dart';
import '../models/operational_lot_status.dart';
import '../models/operational_lot_transition_result.dart';
import '../utils/operational_lot_service.dart';
import 'operational_lot_repository_provider.dart';
import 'operational_lot_service_provider.dart';
import 'operational_lots_provider.dart';

class OperationalLotDetailNotifier extends AsyncNotifier<OperationalLot> {
  OperationalLotDetailNotifier(this.lotId);

  final String lotId;

  @override
  Future<OperationalLot> build() => _load();

  Future<OperationalLot> _load() async {
    final lot = await ref
        .read(operationalLotRepositoryProvider)
        .findById(lotId);
    if (lot == null) {
      throw StateError('OperationalLot não encontrado: $lotId');
    }
    return lot;
  }

  OperationalLotService get _service => ref.read(operationalLotServiceProvider);

  /// Validates and persists a status transition, then keeps the detail and
  /// the shared list consistent.
  Future<OperationalLotTransitionResult> transition(
    OperationalLotStatus to, {
    DateTime? now,
  }) async {
    final result = await _service.transition(id: lotId, to: to, now: now);
    _apply(result);
    return result;
  }

  /// Cancels the lot (`planned`/`preparing` → `cancelled`).
  Future<OperationalLotTransitionResult> cancel({DateTime? now}) async {
    final result = await _service.cancel(lotId, now: now);
    _apply(result);
    return result;
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_load);
  }

  void _apply(OperationalLotTransitionResult result) {
    if (!result.isSuccess || result.lot == null) {
      return;
    }
    state = AsyncValue.data(result.lot!);
    // Keep the list screen in sync after a status change/cancellation.
    ref.read(operationalLotsProvider.notifier).upsert(result.lot!);
  }
}

final operationalLotDetailProvider =
    AsyncNotifierProvider.family<
      OperationalLotDetailNotifier,
      OperationalLot,
      String
    >(OperationalLotDetailNotifier.new);
