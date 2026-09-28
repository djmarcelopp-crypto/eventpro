import 'package:eventpro/features/operations/models/lot_checkpoint.dart';

/// Domain contract for persisting [LotCheckpoint] rows.
abstract class LotCheckpointRepository {
  /// Checkpoints for a given lot, ordered by [LotCheckpoint.occurredAt].
  Future<List<LotCheckpoint>> listByLotId(String lotId);

  Future<LotCheckpoint?> findById(String id);

  Future<void> insert(LotCheckpoint checkpoint);

  Future<void> delete(String id);
}
