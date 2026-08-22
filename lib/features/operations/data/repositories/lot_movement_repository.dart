import 'package:eventpro/features/operations/models/lot_movement.dart';

/// Domain contract for persisting [LotMovement] audit rows.
abstract class LotMovementRepository {
  /// Movements for a given lot, ordered by [LotMovement.occurredAt].
  Future<List<LotMovement>> listByLotId(String lotId);

  Future<LotMovement?> findById(String id);

  Future<void> insert(LotMovement movement);

  Future<void> delete(String id);
}
