import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lot_movement.dart';
import '../models/lot_movement_kind.dart';
import '../models/lot_movement_operation_result.dart';
import '../utils/lot_movement_service.dart';
import 'lot_movement_repository_provider.dart';
import 'lot_movement_service_provider.dart';

class LotMovementsNotifier extends AsyncNotifier<List<LotMovement>> {
  LotMovementsNotifier(this.lotId);

  final String lotId;

  @override
  Future<List<LotMovement>> build() async {
    return ref.read(lotMovementRepositoryProvider).listByLotId(lotId);
  }

  LotMovementService get _service => ref.read(lotMovementServiceProvider);

  /// Registers the departure movement (material leaving).
  Future<LotMovementOperationResult> registerDeparture({
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return _register(
      kind: LotMovementKind.departure,
      lotVehicleId: lotVehicleId,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
    );
  }

  /// Registers the arrival movement (checkpoint at the event venue).
  ///
  /// Operational complement to the lot status — no new lot state is created.
  Future<LotMovementOperationResult> registerArrival({
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return _register(
      kind: LotMovementKind.arrival,
      lotVehicleId: lotVehicleId,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
    );
  }

  /// Registers the return movement (material returning).
  Future<LotMovementOperationResult> registerReturn({
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return _register(
      kind: LotMovementKind.returning,
      lotVehicleId: lotVehicleId,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
    );
  }

  Future<LotMovementOperationResult> _register({
    required LotMovementKind kind,
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) async {
    final result = await _service.register(
      lotId: lotId,
      kind: kind,
      lotVehicleId: lotVehicleId,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
    );
    if (result.isSuccess && result.movement != null) {
      final current = state.value ?? const <LotMovement>[];
      final next = [...current, result.movement!]
        ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
      state = AsyncValue.data(List<LotMovement>.unmodifiable(next));
    }
    return result;
  }
}

final lotMovementsProvider =
    AsyncNotifierProvider.family<
      LotMovementsNotifier,
      List<LotMovement>,
      String
    >(LotMovementsNotifier.new);
