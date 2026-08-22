import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/operational_lot_repository.dart';
import '../models/operational_lot.dart';
import '../models/operational_lot_creation_result.dart';
import '../models/operational_lot_status.dart';
import '../models/operational_lot_transition_result.dart';
import '../utils/operational_lot_service.dart';
import 'operational_lot_repository_provider.dart';
import 'operational_lot_service_provider.dart';

class OperationalLotsNotifier extends AsyncNotifier<List<OperationalLot>> {
  OperationalLotRepository get _repository =>
      ref.read(operationalLotRepositoryProvider);

  OperationalLotService get _service =>
      ref.read(operationalLotServiceProvider);

  @override
  Future<List<OperationalLot>> build() async => _repository.listAll();

  void hydrate(List<OperationalLot> items) {
    state = AsyncValue.data(List<OperationalLot>.unmodifiable(items));
  }

  OperationalLot? findById(String id) {
    final current = state.value;
    if (current == null) {
      return null;
    }
    for (final lot in current) {
      if (lot.id == id) {
        return lot;
      }
    }
    return null;
  }

  /// Loads the full lot list again and replaces state.
  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repository.listAll);
  }

  /// Creates a lot from an approved quote through
  /// [OperationalLotService.createFromQuote]. On success the created lot is
  /// merged into the list state.
  Future<OperationalLotCreationResult> createFromQuote({
    required String quoteId,
    String? responsibleTeamMemberId,
    String? notes,
    DateTime? now,
  }) async {
    final result = await _service.createFromQuote(
      quoteId: quoteId,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
      now: now,
    );
    if (result.isSuccess && result.lot != null) {
      final current = state.value ?? const <OperationalLot>[];
      state = AsyncValue.data(
        List<OperationalLot>.unmodifiable([
          result.lot!,
          ...current,
        ]),
      );
    }
    return result;
  }

  /// Validates and persists a status transition. On success the updated lot
  /// replaces its previous entry in the list state.
  Future<OperationalLotTransitionResult> transition({
    required String id,
    required OperationalLotStatus to,
    DateTime? now,
  }) async {
    final result = await _service.transition(id: id, to: to, now: now);
    _applyTransitionResult(result);
    return result;
  }

  /// Cancels the lot (`planned`/`preparing` → `cancelled`).
  Future<OperationalLotTransitionResult> cancel(
    String id, {
    DateTime? now,
  }) async {
    final result = await _service.cancel(id, now: now);
    _applyTransitionResult(result);
    return result;
  }

  void _applyTransitionResult(OperationalLotTransitionResult result) {
    if (!result.isSuccess || result.lot == null) {
      return;
    }
    final current = state.value;
    if (current == null) {
      return;
    }
    state = AsyncValue.data(
      List<OperationalLot>.unmodifiable([
        for (final lot in current)
          if (lot.id == result.lot!.id) result.lot! else lot,
      ]),
    );
  }

  /// Replaces a lot in the list state (used by detail mutations to keep the
  /// list consistent without a full reload).
  void upsert(OperationalLot lot) {
    final current = state.value;
    if (current == null) {
      return;
    }
    final exists = current.any((item) => item.id == lot.id);
    final next = exists
        ? [
            for (final item in current)
              if (item.id == lot.id) lot else item,
          ]
        : [lot, ...current];
    state = AsyncValue.data(List<OperationalLot>.unmodifiable(next));
  }
}

/// Loads all operational lots, newest first not enforced here (repository
/// returns creation order); the filtered/view providers sort for display.
final operationalLotsProvider =
    AsyncNotifierProvider<OperationalLotsNotifier, List<OperationalLot>>(
      OperationalLotsNotifier.new,
    );
