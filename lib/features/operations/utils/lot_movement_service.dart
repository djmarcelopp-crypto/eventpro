import 'package:eventpro/features/operations/data/repositories/lot_movement_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_vehicle_repository.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_movement_operation_result.dart';
import 'package:eventpro/features/operations/utils/lot_movement_validator.dart';
import 'package:uuid/uuid.dart';

/// Registers departure/return movements on an [OperationalLot].
///
/// Each movement records `lotId`, `lotVehicleId`, `kind`, `occurredAt`,
/// `responsibleTeamMemberId` and `notes`. `lotVehicleId` is required when the
/// lot has vehicles (enforced by [LotMovementValidator]) and may be null when
/// the lot has no vehicle assigned.
///
/// No automatic stock movement and no `Equipment` availability changes (future
/// phases). Finalized/cancelled lots reject new movements.
class LotMovementService {
  LotMovementService({
    required LotMovementRepository movementRepository,
    required OperationalLotRepository lotRepository,
    required LotVehicleRepository vehicleRepository,
    DateTime Function()? clock,
  })  : _movementRepository = movementRepository,
        _lotRepository = lotRepository,
        _vehicleRepository = vehicleRepository,
        _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  static const vehicleNotInLotError =
      'O veículo informado não pertence a este lote';

  final LotMovementRepository _movementRepository;
  final OperationalLotRepository _lotRepository;
  final LotVehicleRepository _vehicleRepository;
  final DateTime Function() _clock;

  /// Registers a movement for the given lot. When the lot has vehicles,
  /// [lotVehicleId] is mandatory; a lot without vehicles may register
  /// movements with `lotVehicleId = null`.
  Future<LotMovementOperationResult> register({
    required String lotId,
    required LotMovementKind kind,
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) async {
    final lot = await _lotRepository.findById(lotId);
    if (lot == null) {
      return LotMovementOperationResult.notFound();
    }
    if (!lot.isOperable) {
      return LotMovementOperationResult.lotClosed();
    }

    final vehicles = await _vehicleRepository.listByLotId(lotId);
    final lotHasVehicles = vehicles.isNotEmpty;

    final timestamp = occurredAt ?? _clock();
    final movement = LotMovement(
      id: _uuid.v7(),
      lotId: lotId,
      lotVehicleId: lotVehicleId,
      kind: kind,
      occurredAt: timestamp,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
      createdAt: timestamp,
    );

    final validation = LotMovementValidator.validate(
      movement,
      lotHasVehicles: lotHasVehicles,
    );
    if (!validation.isValid) {
      return LotMovementOperationResult.validationFailed(validation.errors);
    }

    if (lotVehicleId != null &&
        !vehicles.any((vehicle) => vehicle.id == lotVehicleId)) {
      return LotMovementOperationResult.validationFailed([
        vehicleNotInLotError,
      ]);
    }

    try {
      await _movementRepository.insert(movement);
      return LotMovementOperationResult.success(movement);
    } catch (_) {
      return LotMovementOperationResult.failure();
    }
  }

  /// Registers the departure movement (material leaving the origin).
  Future<LotMovementOperationResult> registerDeparture({
    required String lotId,
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return register(
      lotId: lotId,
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
    required String lotId,
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return register(
      lotId: lotId,
      kind: LotMovementKind.arrival,
      lotVehicleId: lotVehicleId,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
    );
  }

  /// Registers the return movement (material returning from the event).
  Future<LotMovementOperationResult> registerReturn({
    required String lotId,
    String? lotVehicleId,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
  }) {
    return register(
      lotId: lotId,
      kind: LotMovementKind.returning,
      lotVehicleId: lotVehicleId,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
    );
  }
}
