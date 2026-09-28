import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_checkpoint_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_checkpoint_repository.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint.dart';

/// Drift-backed persistence for [LotCheckpoint]. No business rules.
class DriftLotCheckpointRepository implements LotCheckpointRepository {
  DriftLotCheckpointRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotCheckpoint>> listByLotId(String lotId) async {
    final rows = await _database.lotCheckpointsDao.getAllByLotId(lotId);
    return rows.map(LotCheckpointMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotCheckpoint?> findById(String id) async {
    final row = await _database.lotCheckpointsDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotCheckpointMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotCheckpoint checkpoint) async {
    await _database.lotCheckpointsDao.insertRow(
      LotCheckpointMapper.toInsertCompanion(checkpoint),
    );
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.lotCheckpointsDao.deleteById(id);
    if (!deleted) {
      throw StateError('LotCheckpoint not found for delete: $id');
    }
  }
}
